// Only a complete list of known documentation changes can skip Flutter checks.
function lightweight(path) {
  return /^(README|CONTRIBUTING|DESIGN|SECURITY)\.md$/.test(path) ||
    path === 'LICENSE' || /^(docs|changelog)\/.+\.(md|png|jpg|webp)$/.test(path);
}

function needsFlutter(files, { force = false, incomplete = false } = {}) {
  return force || incomplete || files.length === 0 || files.some(file =>
    !lightweight(file.filename) ||
    !!(file.previous_filename && !lightweight(file.previous_filename)));
}

module.exports = { needsFlutter };
