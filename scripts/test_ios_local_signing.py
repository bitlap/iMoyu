#!/usr/bin/env python3
"""不使用 Apple 凭据验证签名失败、中断、并发和清理边界。"""
from contextlib import ExitStack
import json
from pathlib import Path
import subprocess
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch

import ios_local_signing as signing

TEAM = 'TEAM123456'
IDENTITY = 'A' * 40


class SigningTests(unittest.TestCase):
    def setUp(self):
        self.stack = ExitStack()
        self.root = Path(self.stack.enter_context(tempfile.TemporaryDirectory()))
        self.addCleanup(self.stack.close)
        self.key = self.root / 'key.pem'
        self.key.write_text('-----BEGIN PRIVATE KEY-----\ntest\n-----END PRIVATE KEY-----\n')
        self.key.chmod(0o600)
        self.cert = self.root / 'distribution.cer'
        self.cert.write_bytes(b'public certificate')
        self.config = self.root / 'signing.json'
        self.config.write_text(json.dumps({'certificate': str(self.cert), 'private_key': str(self.key)}))
        self.search = ['/original/login.keychain-db']
        self.calls = []
        self.fail_step = None
        self.stack.enter_context(patch.object(signing.Path, 'home', return_value=self.root / 'home'))
        self.stack.enter_context(patch.object(signing, 'run', side_effect=self.security))
        self.details = self.stack.enter_context(patch.object(signing.subprocess, 'run', return_value=
            SimpleNamespace(returncode=0, stderr=f'TeamIdentifier={TEAM}\n'.encode())))

    def security(self, *args):
        self.calls.append(args)
        if self.fail_step and self.fail_step in args:
            raise ValueError('mock signing failure')
        if args[:2] == ('security', 'create-keychain'):
            Path(args[-1]).touch()
        elif args[:2] == ('security', 'delete-keychain'):
            Path(args[-1]).unlink()
        elif args[:2] == ('security', 'find-identity'):
            return f'  1) {IDENTITY} "Apple Distribution: Example ({TEAM})"\n'
        elif args[:2] == ('security', 'list-keychains'):
            if '-s' in args:
                self.search = list(args[args.index('-s') + 1:])
            return '\n'.join(json.dumps(x) for x in self.search)
        return ''

    def test_success_preserves_concurrent_search_list_changes(self):
        with signing.signing_session(self.config, TEAM) as (identity, keychain):
            self.assertTrue(keychain.exists())
            self.assertEqual(identity, IDENTITY)
            self.search.append('/another/app.keychain-db')
        self.assertFalse(keychain.parent.exists())
        self.assertEqual(self.search, ['/original/login.keychain-db', '/another/app.keychain-db'])
        self.assertTrue(any('--verify' in args for args in self.calls))

    def test_import_failure_cleans_temporary_keychain(self):
        self.fail_step = 'import'
        with self.assertRaisesRegex(ValueError, 'mock signing failure'):
            with signing.signing_session(self.config, TEAM):
                self.fail('must not start a build')
        created = next(Path(x[-1]) for x in self.calls if 'create-keychain' in x)
        self.assertFalse(created.parent.exists())
        self.assertEqual(self.search, ['/original/login.keychain-db'])

    def test_child_failure_and_interrupt_clean_up(self):
        for error in (RuntimeError('build failed'), KeyboardInterrupt()):
            with self.subTest(error=type(error).__name__), self.assertRaises(type(error)):
                with signing.signing_session(self.config, TEAM) as (identity, keychain):
                    path = keychain
                    raise error
            self.assertFalse(path.parent.exists())
            self.assertEqual(self.search, ['/original/login.keychain-db'])

    def test_wrong_team_rejected_before_build(self):
        with self.assertRaisesRegex(ValueError, '团队'):
            with signing.signing_session(self.config, 'OTHERTEAM1'):
                self.fail('must not start a build')
        self.assertEqual(self.search, ['/original/login.keychain-db'])

    def test_concurrent_release_fails_without_changing_active_session(self):
        with signing.signing_session(self.config, TEAM) as (identity, keychain):
            active = list(self.search)
            with self.assertRaisesRegex(ValueError, '已有本机签名任务'):
                with signing.signing_session(self.config, TEAM):
                    self.fail('must not start a second build')
            self.assertEqual(self.search, active)
            self.assertTrue(keychain.exists())

    def test_private_key_permissions_and_encryption(self):
        self.key.chmod(0o644)
        with self.assertRaisesRegex(ValueError, '0600'):
            signing.read_config(self.config)
        self.key.chmod(0o600)
        self.key.write_text('-----BEGIN ENCRYPTED PRIVATE KEY-----\n')
        with self.assertRaisesRegex(ValueError, '不会交互询问密码'):
            signing.read_config(self.config)
        self.key.write_text('')
        with self.assertRaisesRegex(ValueError, '不会交互询问密码'):
            signing.read_config(self.config)

    def test_invalid_config_is_rejected(self):
        for data in ({}, {'certificate': 'relative', 'private_key': str(self.key)},
                     {'certificate': str(self.cert), 'private_key': str(self.key), 'intermediates': 'wrong'}):
            self.config.write_text(json.dumps(data))
            with self.subTest(data=data), self.assertRaises(ValueError):
                signing.read_config(self.config)


class CommandTests(unittest.TestCase):
    def test_timeout_and_error_do_not_expose_password(self):
        for result in (SimpleNamespace(returncode=1, stdout=b'', stderr=b'PASSWORD'),
                       subprocess.TimeoutExpired(['security', '-p', 'PASSWORD'], 30)):
            with self.subTest(result=type(result).__name__):
                kwargs = {'side_effect': result} if isinstance(result, Exception) else {'return_value': result}
                with patch.object(signing.subprocess, 'run', **kwargs), self.assertRaises(ValueError) as error:
                    signing.run('security', '-p', 'PASSWORD')
                self.assertNotIn('PASSWORD', str(error.exception))

class LocalReleaseTests(unittest.TestCase):
    def test_mismatched_profile_never_falls_back(self):
        import release_ios as release
        with patch.dict(signing.os.environ, {'IOS_SIGNING_CONFIG': 'configured.json'}), \
                patch.object(release, 'signing_session') as session, patch.object(release, 'run') as system:
            session.return_value.__enter__.return_value = (IDENTITY, Path('signing.keychain-db'))
            with self.assertRaisesRegex(ValueError, '描述文件'):
                with release.local_identity(TEAM, {'B' * 40}):
                    self.fail('must not build')
            system.assert_not_called()
            session.return_value.__exit__.assert_called_once()

    def test_export_check_never_uploads(self):
        import ios_testflight_ci as ci
        import plistlib

        with tempfile.TemporaryDirectory() as tmp, patch.object(ci, 'run', return_value=b'sha'), \
                patch.object(ci, 'verify_app') as verify, patch.object(ci.subprocess, 'run') as command:
            root = Path(tmp)
            keychain = root / 'isolated signing.keychain-db'

            def build(args, **kwargs):
                if '-exportArchive' in args:
                    self.assertEqual(plistlib.loads((root / 'export.plist').read_bytes())
                                     ['signingCertificate'], IDENTITY)
                    destination = Path(args[args.index('-exportPath') + 1])
                    destination.mkdir()
                    (destination / 'app.ipa').touch()

            def tool(*args):
                if args[0] == 'ditto':
                    (Path(args[-1]) / 'Payload/Runner.app').mkdir(parents=True)
                return b'sha'

            command.side_effect = build
            ci.run.side_effect = tool
            ci.deliver(root, root / 'out', TEAM, '0.1.0', '2', dict(ci.TARGETS), True,
                       identity=IDENTITY, keychain=keychain, upload=False)
            self.assertEqual(command.call_count, 3)
            archive = command.call_args_list[1].args[0]
            self.assertIn(f'CODE_SIGN_IDENTITY={IDENTITY}', archive)
            self.assertIn(f'OTHER_CODE_SIGN_FLAGS=--keychain "{keychain}"', archive)
            self.assertEqual(verify.call_count, 2)
            self.assertFalse((root / 'upload.plist').exists())
            self.assertFalse(json.loads((root / 'out/evidence.json').read_text())['uploaded'])
