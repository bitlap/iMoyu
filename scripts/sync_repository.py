"""Sync About with an authenticated maintainer's gh CLI. Never run in PRs."""
import json
from pathlib import Path
import subprocess

REPO = 'repos/bitlap/iMoyu'


def api(endpoint, method='GET', data=None):
    output = subprocess.check_output(
        ['gh', 'api', '--method', method, endpoint] + (['--input', '-'] if data else []),
        input=json.dumps(data).encode() if data else None)
    return json.loads(output)


if __name__ == '__main__':
    settings = json.loads(Path(__file__).with_name('repository.json').read_text())
    topics = set(settings.pop('topics'))
    current = api(REPO)
    if not current['permissions']['admin']:
        raise SystemExit('需要 bitlap/iMoyu 的仓库管理权限')
    changes = {k: v for k, v in settings.items() if current.get(k) != v}
    names = topics.union(current['topics'])
    if len(names) > 20:
        raise SystemExit('合并后超过 20 个 Topics，未进行更改')
    if changes:
        api(REPO, 'PATCH', changes)
    if topics.difference(current['topics']):
        api(REPO + '/topics', 'PUT', {'names': sorted(names)})
    updated = api(REPO)
    if any(updated.get(k) != v for k, v in settings.items()) or topics.difference(updated['topics']):
        raise SystemExit('GitHub 回读结果与预期不符')
    print(updated['description'], updated['homepage'], updated['topics'], sep='\n')
