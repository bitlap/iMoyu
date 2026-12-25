import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/models/sleep.dart';

void main() {
  final day = DateTime(2026, 12, 25);
  DateTime at(int h, [int m = 0]) => DateTime(2026, 12, 25, h, m);
  test('跨日、重复设备和夜间醒来不重复计时', () {
    final sleep = SleepPeriod.mainSleep(day, [
      (at(3), at(7)),
      (at(-1), at(2, 30)),
      (at(0), at(2)),
      (at(6), at(7, 30)),
      (at(13), at(14)),
    ])!;
    expect(sleep.asleep, at(-1));
    expect(sleep.wake, at(7, 30));
    expect(sleep.duration, const Duration(hours: 8));
    expect(sleep.beforeWork(at(9)), 90);
    expect(sleep.beforeWork(at(6)), isNull);
  });
  test('夜班睡眠按醒来日期显示，次日醒来不算今天', () {
    final sleep = SleepPeriod.mainSleep(day, [
      (at(9), at(16)),
      (at(22), at(23, 50)),
      (at(24, 15), at(32)),
    ])!;
    expect(sleep.wake, at(16));
    expect(sleep.duration, const Duration(hours: 7));
    expect(sleep.beforeWork(null), isNull);
  });
  test('无可用数据时不填充作息', () {
    expect(SleepPeriod.mainSleep(day, []), isNull);
    expect(
      SleepPeriod.mainSleep(day, [
        (at(2), at(1)),
        (at(-2), at(-1)),
        (at(23), at(30)),
      ]),
      isNull,
    );
  });
}
