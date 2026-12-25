"""Local TestFlight internal distribution, using an existing macOS signing identity."""
import argparse
import os
from pathlib import Path
import plistlib
import re
import subprocess
import tempfile

from ios_testflight_ci import TARGETS, deliver, run, validate_profile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument('--dry-run', action='store_true')
    mode.add_argument('--upload-internal', action='store_true')
    parser.add_argument('--build', required=True, type=int, choices=range(1, 1000), metavar='1..999')
    args = parser.parse_args()
    version = re.search(r'^version: (\d+\.\d+\.\d+)\+\d+$', Path('pubspec.yaml').read_text(), re.M)[1]
    print('TestFlight', version, args.build, '仅内部测试')
    team = os.environ['APPLE_TEAM_ID']
    identities = run('security', 'find-identity', '-v', '-p', 'codesigning').decode()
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
    if not any(fp in identities for fp in allowed):
        raise SystemExit('本机没有匹配所有描述文件的分发身份')
    if not Path(os.environ['ASC_KEY_PATH']).is_file() or not all(
            os.environ.get(k) for k in ('ASC_KEY_ID', 'ASC_ISSUER_ID')):
        raise SystemExit('App Store Connect 密钥配置不完整')
    if args.dry_run:
        print('预检通过，未归档或上传')
        return
    if run('git', 'status', '--porcelain'):
        raise SystemExit('归档前请检查未提交的改动')
    subprocess.run(['flutter', 'pub', 'get', '--enforce-lockfile'], check=True)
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
            output = Path('build').resolve() / f'testflight-{version}-{args.build}'
            output.parent.mkdir(exist_ok=True)
            deliver(Path(tmp), output, team, version, str(args.build), profiles, True)
    finally:
        for dest in temporary:
            dest.unlink(missing_ok=True)


if __name__ == '__main__':
    main()
