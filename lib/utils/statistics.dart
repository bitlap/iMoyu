double? mean(Iterable<int?> values) {
  final a = values.whereType<int>().toList();
  return a.isEmpty ? null : a.reduce((a, b) => a + b) / a.length;
}
