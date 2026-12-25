const assert = require('node:assert/strict');
const { needsFlutter } = require('./ci_scope.cjs');
const docs = [{filename: 'README.md'}, {filename: 'docs/preview.png'}];
assert.equal(needsFlutter(docs), false);
assert.equal(needsFlutter(docs, {force: true}), true);
assert.equal(needsFlutter(docs, {incomplete: true}), true);
assert.equal(needsFlutter([]), true);
assert.equal(needsFlutter([{filename: 'README.md', previous_filename: 'lib/main.dart'}]), true);
assert.equal(needsFlutter([...docs, {filename: 'scripts/test_release.py'}]), true);
