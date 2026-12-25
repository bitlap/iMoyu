"""Fast checks shared by CI, release drafting and TestFlight."""
import os
from pathlib import Path
import re

from ios_testflight_ci import metadata


def check_modules():
    for layer, allowed in [('utils', {'utils'}), ('config', {'config', 'utils'}),
                           ('models', {'config', 'models', 'utils'}),
                           ('services', {'config', 'models', 'services', 'utils'})]:
        for path in Path('lib', layer).rglob('*.dart'):
            for uri in re.findall(r'''^(?:import|export|part) ['"]([^'"]+)''', path.read_text(), re.M):
                if uri.startswith('dart:') and uri != 'dart:ui':
                    continue
                if uri.startswith('package:imoyu/'):
                    dep = uri.split('/')[1]
                elif uri.startswith(('package:', 'dart:')):
                    if layer == 'services' and uri == 'package:flutter/services.dart':
                        continue
                    dep = uri
                else:
                    dep = (path.parent / uri).resolve().relative_to(Path('lib').resolve()).parts[0]
                if dep not in allowed:
                    raise ValueError(f'非法模块依赖 {path} → {uri}')


if __name__ == '__main__':
    check_modules()
    version, _ = metadata(Path('pubspec.yaml').read_text(), os.getenv('GITHUB_REF', ''),
                          os.getenv('GITHUB_RUN_NUMBER', '1'))
    notes = Path(f'changelog/{version}.md').read_text().strip()
    if not notes.startswith(f'# 摸鱼鱼 {version}\n') or '\n- ' not in notes:
        raise ValueError('请补充同版本的中文更新说明')
    beta = Path(f'changelog/testflight/{version}.md').read_text().strip()
    if not beta.startswith(f'摸鱼鱼 {version} 内测\n') or len(beta) > 4000:
        raise ValueError('请检查对应版本的 TestFlight 测试说明')
    if os.getenv('GITHUB_OUTPUT'):
        with open(os.environ['GITHUB_OUTPUT'], 'a') as output:
            print(f'version={version}', file=output)
    print(f'模块依赖和 v{version} 发布说明检查通过')
