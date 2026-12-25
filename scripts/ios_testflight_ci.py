#!/usr/bin/env python3
"""本地及 CI 共用的发布校验与证据。本机与 CI 分别管理临时钥匙串。"""
import base64
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import secrets
import shutil
import subprocess
import sys
import tempfile

APP = 'org.bitlap.moyuyu'
WIDGET = f'{APP}.PunchWidget'
REPORT = f'{APP}.WorkReport'
TARGETS = {APP: 'APP', WIDGET: 'WIDGET'}
if 'com.apple.developer.family-controls' in plistlib.loads(
        (Path(__file__).resolve().parents[1] / 'ios/Runner/Runner.entitlements').read_bytes()):
    TARGETS[REPORT] = 'REPORT'


def check_capabilities(ent, bundle):
    if REPORT in TARGETS and bundle in (APP, REPORT) and ent.get('com.apple.developer.family-controls') is not True:
        raise ValueError(f'{bundle} 缺少 Family Controls 分发权限')
    if bundle == APP and ent.get('com.apple.developer.healthkit') is not True:
        raise ValueError('主应用缺少 HealthKit 权限')


def run(*args):
    result = subprocess.run(args, capture_output=True, check=False)
    if result.returncode:
        # 工具错误可能包含证书身份或密钥正文，不直接回显。
        raise ValueError(f'{Path(args[0]).name} 执行失败，请检查签名配置。')
    return result.stdout


def metadata(text, ref, run_number):
    match = re.search(r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$', text, re.M)
    if not match:
        raise ValueError('pubspec.yaml 缺少有效版本。')
    version = match[1]
    if ref.startswith('refs/tags/') and ref != f'refs/tags/v{version}':
        raise ValueError('发布 tag 必须为 v<pubspec 版本>。')
    if not re.fullmatch(r'[1-9]\d*', run_number) or int(run_number) >= 90_000_000:
        raise ValueError('无效或超出号段的 GitHub run_number。')
    number = int(run_number)
    build = f'{1000 + number // 10000}.{number // 100 % 100}.{number % 100}'
    return version, build


def validate_profile(profile, bundle, now=None):
    now = now or dt.datetime.now(dt.timezone.utc)
    team = profile.get('TeamIdentifier', [''])[0]
    prefix = profile.get('ApplicationIdentifierPrefix', [''])[0]
    uuid = profile.get('UUID', '')
    ent = profile.get('Entitlements', {})
    expiry = profile.get('ExpirationDate')
    if expiry and expiry.tzinfo is None:
        expiry = expiry.replace(tzinfo=dt.timezone.utc)
    if (not re.fullmatch(r'[A-Z0-9]{10}', team) or
            not re.fullmatch(r'[A-Fa-f0-9]{8}(?:-[A-Fa-f0-9]{4}){3}-[A-Fa-f0-9]{12}', uuid) or
            not prefix or ent.get('application-identifier') != f'{prefix}.{bundle}' or
            ent.get('com.apple.developer.team-identifier') != team or
            profile.get('ProvisionedDevices') is not None or
            profile.get('ProvisionsAllDevices') or ent.get('get-task-allow') or
            not expiry or expiry <= now):
        raise ValueError(f'{bundle} 需要匹配且有效的 App Store 描述文件')
    check_capabilities(ent, bundle)
    certificates = {hashlib.sha1(cert).hexdigest().upper()
                    for cert in profile.get('DeveloperCertificates', [])}
    if not certificates:
        raise ValueError('描述文件缺少分发证书。')
    return team, uuid, certificates


def private_file(path, data):
    with path.open("wb", opener=lambda p, flags: os.open(p, flags, 0o600)) as stream:
        stream.write(data)


def ci_root():
    if sys.platform != 'darwin' or os.environ.get('GITHUB_ACTIONS') != 'true':
        raise ValueError('签名 setup/cleanup 仅支持 GitHub 托管 macOS runner。')
    temp = Path(os.environ['RUNNER_TEMP']).resolve()
    return temp / 'imoyu-ios-signing'


def write_env(values):
    with open(os.environ['GITHUB_ENV'], 'a') as handle:
        for name, value in values.items():
            if '\n' in str(value) or '\r' in str(value):
                raise ValueError('环境配置不能包含换行。')
            handle.write(f'{name}={value}\n')


def setup():
    root = ci_root()
    root.mkdir(mode=0o700)
    state = {'keychains': [], 'profiles': []}
    state_path = root / 'state.json'
    private_file(state_path, json.dumps(state).encode())
    required = ['IOS_DISTRIBUTION_CERTIFICATE_BASE64', 'IOS_CERTIFICATE_PASSWORD',
                *(f'IOS_{label}_PROFILE_BASE64' for label in TARGETS.values()),
                'ASC_KEY_ID', 'ASC_ISSUER_ID', 'ASC_PRIVATE_KEY']
    for name in required:
        if not os.environ.get(name):
            raise ValueError(f'缺少 GitHub Secret：{name}')
    key_id, issuer = os.environ['ASC_KEY_ID'], os.environ['ASC_ISSUER_ID']
    if not re.fullmatch(r'[A-Za-z0-9]+', key_id) or not re.fullmatch(
            r'[A-Fa-f0-9]{8}(?:-[A-Fa-f0-9]{4}){3}-[A-Fa-f0-9]{12}', issuer):
        raise ValueError('App Store Connect API Key 标识格式无效。')
    key = root / f'AuthKey_{key_id}.p8'
    private_file(key, os.environ['ASC_PRIVATE_KEY'].encode())
    key_details = run('openssl', 'pkey', '-in', str(key), '-text', '-noout')
    if b'prime256v1' not in key_details and b'P-256' not in key_details:
        raise ValueError('ASC_PRIVATE_KEY 需要有效的 P-256 API 私钥。')
    p12 = root / 'distribution.p12'
    private_file(p12, base64.b64decode(''.join(os.environ[required[0]].split()), validate=True))
    profiles = []
    for bundle, label in TARGETS.items():
        secret = f'IOS_{label}_PROFILE_BASE64'
        path = root / f'{bundle}.mobileprovision'
        private_file(path, base64.b64decode(''.join(os.environ[secret].split()), validate=True))
        details = plistlib.loads(run('security', 'cms', '-D', '-i', str(path)))
        team, uuid, certs = validate_profile(details, bundle)
        profiles.append((path, team, uuid, certs))
    if len({profile[1] for profile in profiles}) != 1:
        raise ValueError('各目标的描述文件不属于同一团队。')
    keychain = root / 'distribution.keychain-db'
    state['keychains'] = re.findall(r'"([^"]+)"', run('security', 'list-keychains', '-d', 'user').decode())
    private_file(state_path, json.dumps(state).encode())
    password = secrets.token_urlsafe(32)
    run('security', 'create-keychain', '-p', password, str(keychain))
    run('security', 'set-keychain-settings', '-lut', '21600', str(keychain))
    run('security', 'unlock-keychain', '-p', password, str(keychain))
    run('security', 'import', str(p12), '-P', os.environ['IOS_CERTIFICATE_PASSWORD'],
        '-T', '/usr/bin/codesign', '-t', 'cert', '-f', 'pkcs12', '-k', str(keychain))
    run('security', 'set-key-partition-list', '-S', 'apple-tool:,apple:,codesign:', '-s', '-k', password, str(keychain))
    run('security', 'list-keychains', '-d', 'user', '-s', str(keychain), *state['keychains'])
    identities = run('security', 'find-identity', '-v', '-p', 'codesigning', str(keychain)).decode()
    allowed = set.intersection(*(profile[3] for profile in profiles))
    if not any(cert in identities for cert in allowed):
        raise ValueError('导入的有效签名身份与描述文件不匹配。')
    for path, _, uuid, _ in profiles:
        for directory in ['Library/MobileDevice/Provisioning Profiles',
                          'Library/Developer/Xcode/UserData/Provisioning Profiles']:
            dest = Path.home() / directory / f'{uuid}.mobileprovision'
            dest.parent.mkdir(parents=True, exist_ok=True)
            if dest.exists():
                raise ValueError('临时 runner 存在同名描述文件，拒绝覆盖。')
            state['profiles'].append(str(dest))
            private_file(state_path, json.dumps(state).encode())
            shutil.copyfile(path, dest)
            dest.chmod(0o600)
    # 不将私钥、证书密码写入 GITHUB_ENV 或发布产物。
    write_env({'ASC_KEY_PATH': key, 'APPLE_TEAM_ID': profiles[0][1],
               **{f'IMOYU_{label}_PROFILE': profile[2]
                  for label, profile in zip(TARGETS.values(), profiles)}})
    print('临时分发签名与 API 认证配置完成。')


def cleanup():
    root = ci_root()
    if not root.exists():
        return
    state = json.loads((root / 'state.json').read_text())
    errors = []
    try:
        if state['keychains']:
            run('security', 'list-keychains', '-d', 'user', '-s', *state['keychains'])
    except ValueError as error:
        errors.append(error)
    try:
        keychain = root / 'distribution.keychain-db'
        if keychain.exists():
            run('security', 'delete-keychain', str(keychain))
    except ValueError as error:
        errors.append(error)
    finally:
        for path in state['profiles']:
            Path(path).unlink(missing_ok=True)
        shutil.rmtree(root)
    if errors:
        raise ValueError('临时文件已清理，但钥匙串恢复或删除失败，请检查 runner。')


def export_options(team, profiles, destination, internal, identity='Apple Distribution'):
    options = dict(method='app-store-connect', destination=destination, teamID=team,
                   signingStyle='manual', signingCertificate=identity,
                   provisioningProfiles=profiles, uploadSymbols=True,
                   manageAppVersionAndBuildNumber=False)
    if destination == 'upload' and internal:
        options['testFlightInternalTestingOnly'] = True
    return options


def verify_contents(app, version, build):
    # WidgetKit and ExtensionKit are embedded in different directories.
    bundles = [app, *sorted(app.glob('PlugIns/*.appex')), *sorted(app.glob('Extensions/*.appex'))]
    remaining = set(TARGETS)
    manifest = plistlib.loads((app / 'PrivacyInfo.xcprivacy').read_bytes())
    if not any(entry.get('NSPrivacyAccessedAPIType') == 'NSPrivacyAccessedAPICategoryUserDefaults'
               and 'CA92.1' in entry.get('NSPrivacyAccessedAPITypeReasons', [])
               for entry in manifest.get('NSPrivacyAccessedAPITypes', [])):
        raise ValueError('隐私清单缺少 UserDefaults 的访问原因')
    verified = {}
    for bundle in bundles:
        info = plistlib.loads((bundle / 'Info.plist').read_bytes())
        identifier = info['CFBundleIdentifier']
        if (identifier not in remaining or (bundle == app) != (identifier == APP)
                or info['CFBundleShortVersionString'] != version or info['CFBundleVersion'] != build):
            raise ValueError('主应用或扩展的标识、版本、构建号不匹配')
        if identifier == APP:
            for key in ('NSHealthShareUsageDescription', 'NSHealthUpdateUsageDescription'):
                if not info.get(key, '').strip():
                    raise ValueError(f'主应用缺少健康权限说明 {key}')
        remaining.remove(identifier)
        verified[identifier] = bundle
    if remaining:
        raise ValueError(f'缺少扩展 {remaining}')
    return verified


def verify_app(app, version, build, team):
    for identifier, bundle in verify_contents(app, version, build).items():
        run('codesign', '--verify', '--deep', '--strict', str(bundle))
        ent = plistlib.loads(run('codesign', '-d', '--entitlements', ':-', str(bundle)))
        if (ent.get('com.apple.developer.team-identifier') != team or ent.get('get-task-allow')
                or not ent.get('application-identifier', '').endswith('.' + identifier)):
            raise ValueError('签名团队、应用标识或分发权限异常')
        if REPORT not in TARGETS and 'com.apple.developer.family-controls' in ent:
            raise ValueError('本构建不应包含 Family Controls 签名权限')
        check_capabilities(ent, identifier)


def release():
    root = ci_root()
    team = os.environ['APPLE_TEAM_ID']
    version, build = metadata(Path('pubspec.yaml').read_text(), os.environ['GITHUB_REF'],
                              os.environ['GITHUB_RUN_NUMBER'])
    profiles = {bundle: os.environ[f'IMOYU_{label}_PROFILE'] for bundle, label in TARGETS.items()}
    internal = os.environ['INTERNAL_ONLY'] != 'false'
    deliver(root, root.parent / 'imoyu-release', team, version, build, profiles, internal)


def deliver(root, output, team, version, build, profiles, internal, *,
            identity='Apple Distribution', keychain=None, upload=True):
    output.mkdir()
    evidence = dict(commit=run('git', 'rev-parse', 'HEAD').decode().strip(),
                    version=version, build=build, internal_only=internal,
                    uploaded=False, apple_processing='unverified')
    record = output / 'evidence.json'
    record.write_text(json.dumps(evidence, indent=2))
    archive = output / 'Runner.xcarchive'
    auth = ['-authenticationKeyPath', os.environ['ASC_KEY_PATH'],
            '-authenticationKeyID', os.environ['ASC_KEY_ID'],
            '-authenticationKeyIssuerID', os.environ['ASC_ISSUER_ID']] if upload else []
    flags = [f'OTHER_CODE_SIGN_FLAGS=--keychain "{keychain}"'] if keychain else []
    subprocess.run(['flutter', 'build', 'ios', '--release', '--no-pub', '--config-only', '--no-codesign',
                    f'--build-name={version}', f'--build-number={build}'], check=True)
    subprocess.run(['xcodebuild', '-workspace', 'ios/Runner.xcworkspace', '-scheme', 'Runner',
                    '-configuration', 'Release', '-destination', 'generic/platform=iOS',
                    '-archivePath', archive, f'DEVELOPMENT_TEAM={team}', 'CODE_SIGN_STYLE=Manual',
                    f'CODE_SIGN_IDENTITY={identity}', *flags, f'MARKETING_VERSION={version}',
                    f'CURRENT_PROJECT_VERSION={build}',
                    *(f'IMOYU_{label}_PROFILE={profiles[bundle]}' for bundle, label in TARGETS.items()),
                    'archive'], check=True)
    verify_app(archive / 'Products/Applications/Runner.app', version, build, team)
    for destination in (('export', 'upload') if upload else ('export',)):
        options = root / f'{destination}.plist'
        options.write_bytes(plistlib.dumps(export_options(team, profiles, destination, internal, identity)))
        subprocess.run(['xcodebuild', '-exportArchive', '-archivePath', archive,
                        '-exportOptionsPlist', options, '-exportPath', output / destination, *auth],
                       check=True)
        if destination == 'export':
            ipa, = (output / 'export').glob('*.ipa')
            with tempfile.TemporaryDirectory() as tmp:
                run('ditto', '-x', '-k', str(ipa), tmp)
                app, = (Path(tmp) / 'Payload').glob('*.app')
                verify_app(app, version, build, team)
            run('git', 'diff', '--exit-code', 'HEAD', '--', 'pubspec.lock')
    if not upload:
        print('归档、导出及 IPA 签名校验通过，未上传。')
        return
    evidence['uploaded'] = True
    record.write_text(json.dumps(evidence, indent=2))
    message = (f'已提交 TestFlight {version} ({build})，仅内部测试 {internal}。'
               'Apple 处理状态和测试组可用性待确认。')
    print(message)
    if 'GITHUB_STEP_SUMMARY' in os.environ:
        with open(os.environ['GITHUB_STEP_SUMMARY'], 'a') as summary:
            print(message, file=summary)


if __name__ == '__main__':
    {'setup': setup, 'cleanup': cleanup, 'release': release}[sys.argv[1]]()
