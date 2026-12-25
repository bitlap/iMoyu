import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/config/catalog.dart';
import 'package:imoyu/models/commute.dart';
import 'package:imoyu/models/day_note.dart';
import 'package:imoyu/models/day_review.dart';
import 'package:imoyu/models/journal_entry.dart';
import 'package:imoyu/models/routine.dart';
import 'package:imoyu/models/sleep.dart';
import 'package:imoyu/models/week_summary.dart';

void main() {
  const key = '2026-12-25';
  const metro = Commute('地铁', 12, 30, 10, cost: 8);
  final raw = {
    'start': '${key}T09:00',
    'end': '${key}T19:30',
    'plan': const Routine().times,
    'trip': metro.data,
    'activityKeys': ['video', 'calls', 'revisions', 'praise'],
    'totalMinutes': 60,
    'minutes': 60,
    'sky': skies[1],
    'mood': feelings[1],
    'weatherInfo': '35°C · 13:00',
  };
  test('天气不覆盖行为组合，收入仅参与当前页面的点评', () {
    final saved = jsonEncode(raw);
    final entry = JournalEntry(key, raw);
    final today = DayReview(entry, hourly: 64);
    expect(today.headline, contains('版本展'));
    final text = today.details.join();
    for (final phrase in [
      '净工时9小时30分',
      '比计划晚打卡1小时30分',
      '地铁往返约1小时8分',
      '8趟',
      '35°C',
      '收到表扬',
    ]) {
      expect(text, contains(phrase));
    }
    expect(DayReview(entry).details.join(), isNot(contains('车费')));
    expect(jsonEncode(raw), saved);
  });
  test('夜班按次日计算，漏打卡不猜测全天工时', () {
    final night = {
      ...raw,
      'start': '${key}T22:00',
      'end': '2026-12-26T07:00',
      'plan': const Routine(begin: 1320, finish: 360, lunch: false).times,
    };
    final lines = DayReview(JournalEntry(key, night)).details.join();
    expect(lines, contains('跨夜班，净工时9小时，比计划晚打卡1小时'));
    final open = DayReview(JournalEntry(key, {...night, 'end': null}));
    expect(open.details.join(), contains('只记了上班时间'));
    expect(open.details.join(), isNot(contains('净工时')));
  });
  test('比较排除当天、未来、七天之前和没有评分的日子，历史压力按快照', () {
    final current = JournalEntry(key, {
      'activityKeys': ['emergency', 'calls', 'overtime'],
    });
    final records = <String, dynamic>{
      for (final i in [17, 19, 20, 25, 26])
        '2026-12-$i': {
          'activityKeys': ['early'],
        },
      '2026-12-22': {'mood': feelings[1]},
    };
    expect(DayReview(current, records: records).comparison, isNull);
    records['2026-12-18'] = {
      'snapshot': scoreSnapshot({
        'activityKeys': ['early'],
      }),
    };
    expect(DayReview(current, records: records).comparison, contains('高60分'));
    for (final i in [20, 23]) {
      records['2026-12-$i'] = {
        'activityKeys': ['overtime'],
      };
    }
    expect(DayReview(current, records: records).comparison, contains('已有2天'));
  });
  test('睡眠仅作即时提示，跨夜醒来不倒算上班', () {
    final wake = DateTime(2026, 12, 25, 8, 15);
    final sleep = SleepPeriod(
      wake.subtract(const Duration(hours: 5)),
      wake,
      const Duration(hours: 5),
    );
    expect(
      sleepNote(
        sleep,
        wake.subtract(const Duration(hours: 1)),
        metro,
        feelings[4],
        80,
      ),
      isNull,
    );
    expect(sleepNote(sleep, null, null, feelings[4], null), contains('疲惫'));
    expect(
      sleepNote(sleep, DateTime(2026, 12, 25, 9), metro, '', null),
      contains('约剩11分钟'),
    );
  });
  test('周报识别重复压力源、超出排班的工时和好事', () {
    final w = WeekSummary({
      key: raw,
      '2026-12-24': {
        ...raw,
        'start': '2026-12-24T09:00',
        'end': '2026-12-24T19:30',
      },
    }, DateTime.parse(key));
    expect(w.reflection, contains('2天记了'));
    expect(w.reflection, contains('多了3小时'));
    expect(w.reflection, contains('2天记下了好事'));
    expect(WeekSummary({}, DateTime.parse(key)).reflection, isNull);
  });
  test('相邻班次只扣上一程回家和下一程上班，不把间隔当成睡眠', () {
    final review = DayReview(
      JournalEntry(key, raw),
      records: {
        '2026-12-24': {
          ...raw,
          'start': '2026-12-24T09:00',
          'end': '2026-12-24T21:00',
          'trip': const Commute('地铁', 12, 30, 10, inbound: 46).data,
        },
      },
    );
    expect(review.betweenShifts, contains('相隔12小时'));
    expect(review.betweenShifts, contains('10小时40分'));
    expect(review.betweenShifts, isNot(contains('睡眠')));
    final conflict = DayReview(
      JournalEntry(key, {
        ...raw,
        'activityKeys': ['ontime', 'emergency'],
      }),
    );
    expect(conflict.headline, contains('核对'));
    expect(conflict.headline, isNot(contains('加班')));
  });
  test('所有行为都能单独生成点评', () {
    for (final item in items) {
      final review = DayReview(
        JournalEntry(key, {
          'activityKeys': [item.$5],
        }),
      );
      expect(review.headline, isNotEmpty);
      expect(review.details.join(), isNot(contains('null')));
    }
  });
}
