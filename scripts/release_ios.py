"""Local TestFlight internal distribution, using an existing macOS signing identity."""
import argparse
import json
import signal
import sys
from contextlib import contextmanager
import os
from pathlib import Path
import plistlib
import re
import subprocess
import tempfile

from ios_local_signing import signing_session
from ios_testflight_ci import TARGETS, deliver, run, validate_profile


def load_settings():
    path = Path.home() / '.config/imoyu/release.json'
    if not path.exists():
        return
    data = json.loads(path.read_text())
    for name in ('APPLE_TEAM_ID', 'ASC_KEY_PATH', 'ASC_KEY_ID', 'ASC_ISSUER_ID',
                 'IOS_SIGNING_CONFIG', *(f'IOS_{label}_PROFILE_PATH' for label in TARGETS.values())):
        if name in data:
            os.environ.setdefault(name, data[name])


@contextmanager
def local_identity(team, allowed):
    config = os.environ.get('IOS_SIGNING_CONFIG')
    if config:
        with signing_session(config, team) as (identity, keychain):
            if identity not in allowed:
                raise ValueError('隔离证书与应用描述文件不匹配')
            yield identity, keychain
        return
    identities = run('security', 'find-identity', '-v', '-p', 'codesigning').decode()
    identity = next((fp for fp in sorted(allowed) if fp in identities), None)
    if not identity:
        raise ValueError('本机没有匹配所有描述文件的分发身份')
    print('未配置隔离签名，将使用系统钥匙串。')
    yield identity, None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument('--dry-run', action='store_true')
    mode.add_argument('--verify-export', action='store_true', help='本地签名并导出验证，不上传')
    mode.add_argument('--upload-internal', action='store_true')
    parser.add_argument('--build', required=True, type=int, choices=range(1, 1000), metavar='1..999')
    args = parser.parse_args()
    load_settings()
    version = re.search(r'^version: (\d+\.\d+\.\d+)\+\d+$', Path('pubspec.yaml').read_text(), re.M)[1]
    print('TestFlight', version, args.build, '仅内部测试')
    team = os.environ['APPLE_TEAM_ID']
    profiles = {}
    allowed = None
    for bundle, label in TARGETS.items():
        path = Path(os.environ[f'IOS_{label}_PROFILE_PATH']).resolve()
        contents = plistlib.loads(run('security', 'cms', '-D', '-i', str(path)))
        try:
            owner, uuid, fingerprints = validate_profile(contents, bundle)
            if owner != team:
                raise ValueError('团队不匹配')
        except ValueError as error:
            print(error)
            continue
        print(bundle, '描述文件验证通过')
        profiles[bundle] = uuid
        allowed = fingerprints if allowed is None else fingerprints & allowed
    if set(profiles) != set(TARGETS):
        raise SystemExit('分发权限不完整，未归档或上传')
    if not allowed:
        raise SystemExit('各目标的分发证书不一致')
    if not args.verify_export and (not Path(os.environ.get('ASC_KEY_PATH', '')).is_file() or not all(
            os.environ.get(k) for k in ('ASC_KEY_ID', 'ASC_ISSUER_ID'))):
        raise SystemExit('App Store Connect 密钥配置不完整')
    if not args.dry_run:
        if run('git', 'status', '--porcelain'):
            raise SystemExit('归档前请检查未提交的改动')
        subprocess.run(['flutter', 'pub', 'get', '--enforce-lockfile'], check=True)
    with local_identity(team, allowed) as (identity, keychain):
        if args.dry_run:
            print('预检通过，未归档或上传')
            return
        build_local(args, profiles, team, version, identity, keychain)


def build_local(args, profiles, team, version, identity, keychain):
    installed = Path.home() / 'Library/Developer/Xcode/UserData/Provisioning Profiles'
    installed.mkdir(parents=True, exist_ok=True)
    temporary = []
    try:
        for bundle, label in TARGETS.items():
            dest = installed / (profiles[bundle] + '.mobileprovision')
            content = Path(os.environ[f'IOS_{label}_PROFILE_PATH']).read_bytes()
            if dest.exists():
                if dest.read_bytes() != content:
                    raise SystemExit('同名描述文件内容不同，停止以免覆盖')
                continue
            with dest.open('xb') as stream:
                temporary.append(dest)
                dest.chmod(0o600)
                stream.write(content)
        with tempfile.TemporaryDirectory() as tmp:
            output = (Path(tmp) / 'verification' if args.verify_export else
                      Path('build').resolve() / f'testflight-{version}-{args.build}')
            output.parent.mkdir(exist_ok=True)
            deliver(Path(tmp), output, team, version, str(args.build), profiles, True,
                    identity=identity, keychain=keychain, upload=args.upload_internal)
    finally:
        for dest in temporary:
            dest.unlink(missing_ok=True)


if __name__ == '__main__':
    signal.signal(signal.SIGTERM, lambda signum, frame: sys.exit(128 + signum))
    try:
        main()
    except (KeyError, OSError, ValueError, subprocess.TimeoutExpired) as error:
        raise SystemExit(str(error) if type(error) is ValueError else
                         '请检查本地签名设置、描述文件和发布凭据。') from None
