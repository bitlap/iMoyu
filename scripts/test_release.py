import datetime as dt
import unittest
from unittest.mock import patch
from ios_testflight_ci import TARGETS

from ios_testflight_ci import APP, WIDGET, REPORT, metadata, validate_profile, export_options


class ReleaseTests(unittest.TestCase):
    def test_version(self):
        source = 'version: 0.1.0+1'
        self.assertEqual(metadata(source, 'refs/tags/v0.1.0', '101'), ('0.1.0', '1000.1.1'))
        with self.assertRaises(ValueError):
            metadata(source, 'refs/tags/v0.2.0', '1')
        with self.assertRaises(ValueError):
            metadata(source, 'refs/heads/main', '0')

    def test_internal_only(self):
        for dest, internal in [('export', True), ('upload', True), ('upload', False)]:
            options = export_options('EXAMPLETEA', {}, dest, internal)
            self.assertEqual(options.get('testFlightInternalTestingOnly', False),
                             dest == 'upload' and internal)
            self.assertFalse(options['manageAppVersionAndBuildNumber'])

    @patch.dict(TARGETS, {REPORT: 'REPORT'})
    def test_profile(self):
        now = dt.datetime.now(dt.timezone.utc)
        team = 'EXAMPLETEA'
        for bundle in [APP, WIDGET, REPORT]:
            ent = {'application-identifier': f'{team}.{bundle}',
                   'com.apple.developer.team-identifier': team}
            profile = dict(TeamIdentifier=[team], ApplicationIdentifierPrefix=[team],
                           UUID='12345678-1234-1234-1234-123456789abc', DeveloperCertificates=[b'cert'],
                           ExpirationDate=now + dt.timedelta(days=1), Entitlements=ent)
            if bundle != WIDGET:
                with self.assertRaises(ValueError):
                    validate_profile(profile, bundle, now)
                ent['com.apple.developer.family-controls'] = True
            if bundle == APP:
                with self.assertRaises(ValueError):
                    validate_profile(profile, bundle, now)
                ent['com.apple.developer.healthkit'] = True
            self.assertEqual(validate_profile(profile, bundle, now)[0], team)
            with self.assertRaises(ValueError):
                validate_profile(profile, bundle, now + dt.timedelta(days=2))
            with self.assertRaises(ValueError):
                validate_profile(dict(profile, ProvisionedDevices=['device']), bundle, now)

    def test_embedded_extensions(self):
        import plistlib
        from pathlib import Path
        from tempfile import TemporaryDirectory
        from ios_testflight_ci import verify_contents

        with TemporaryDirectory() as temp:
            app = Path(temp)
            manifest = app / 'PrivacyInfo.xcprivacy'
            manifest.write_bytes(Path('ios/Runner/PrivacyInfo.xcprivacy').read_bytes())
            for name, identifier in [('.', APP), ('PlugIns/PunchWidget.appex', WIDGET),
                                     ('Extensions/WorkReport.appex', REPORT)]:
                directory = app / name
                directory.mkdir(parents=True, exist_ok=True)
                (directory / 'Info.plist').write_bytes(plistlib.dumps({
                    'CFBundleIdentifier': identifier, 'CFBundleShortVersionString': '0.1.0',
                    'CFBundleVersion': '1', 'NSHealthShareUsageDescription': '读取睡眠',
                    'NSHealthUpdateUsageDescription': '不写入数据'}))
            with patch.dict(TARGETS, {REPORT: 'REPORT'}):
                self.assertEqual(set(verify_contents(app, '0.1.0', '1')), {APP, WIDGET, REPORT})
            with patch.dict(TARGETS, {APP: 'APP', WIDGET: 'WIDGET'}, clear=True):
                with self.assertRaises(ValueError):
                    verify_contents(app, '0.1.0', '1')
            with self.assertRaises(ValueError):
                verify_contents(app, '0.1.0', '2')
            report = app / 'Extensions/WorkReport.appex'
            report.rename(app / 'missing')
            with patch.dict(TARGETS, {REPORT: 'REPORT'}):
                with self.assertRaisesRegex(ValueError, '缺少扩展'):
                    verify_contents(app, '0.1.0', '1')
            with patch.dict(TARGETS, {APP: 'APP', WIDGET: 'WIDGET'}, clear=True):
                self.assertEqual(set(verify_contents(app, '0.1.0', '1')), {APP, WIDGET})
            info_path = app / 'Info.plist'
            info = plistlib.loads(info_path.read_bytes())
            del info['NSHealthUpdateUsageDescription']
            info_path.write_bytes(plistlib.dumps(info))
            with self.assertRaisesRegex(ValueError, 'NSHealthUpdateUsageDescription'):
                verify_contents(app, '0.1.0', '1')
            manifest.write_bytes(plistlib.dumps({}))
            with self.assertRaisesRegex(ValueError, 'UserDefaults'):
                verify_contents(app, '0.1.0', '1')
