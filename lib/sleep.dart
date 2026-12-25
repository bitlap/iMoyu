class SleepPeriod {
  final DateTime asleep, wake;
  final Duration duration;
  const SleepPeriod(this.asleep, this.wake, this.duration);

  // 合并重叠来源，短暂中断归入同一段，但空档不计入睡眠。
  static SleepPeriod? mainSleep(
    DateTime day,
    List<(DateTime, DateTime)> samples,
  ) {
    final sorted = samples.where((s) => s.$2.isAfter(s.$1)).toList()
      ..sort((a, b) => a.$1.compareTo(b.$1));
    SleepPeriod? best, current;
    void consider(SleepPeriod? s) {
      if (s == null ||
          s.wake.year != day.year ||
          s.wake.month != day.month ||
          s.wake.day != day.day ||
          s.duration.inMinutes < 1) {
        return;
      }
      if (best == null || s.duration > best!.duration) best = s;
    }

    for (final (begin, end) in sorted) {
      final last = current;
      if (last == null ||
          begin.difference(last.wake) > const Duration(minutes: 90)) {
        consider(last);
        current = SleepPeriod(begin, end, end.difference(begin));
      } else if (end.isAfter(last.wake)) {
        current = SleepPeriod(
          last.asleep,
          end,
          last.duration +
              end.difference(begin.isAfter(last.wake) ? begin : last.wake),
        );
      }
    }
    consider(current);
    return best;
  }

  int? beforeWork(DateTime? start) {
    if (start == null || start.isBefore(wake)) return null;
    return start.difference(wake).inMinutes;
  }
}
