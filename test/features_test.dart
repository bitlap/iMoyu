import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/config/catalog.dart';
import 'package:imoyu/models/commute.dart';
import 'package:imoyu/models/journal_entry.dart';
import 'package:imoyu/models/routine.dart';
import 'package:imoyu/models/week_summary.dart';
import 'package:imoyu/services/native_channel.dart';
import 'package:imoyu/widgets/common/style.dart';
import 'package:imoyu/widgets/home/home.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Weekly summary does not average unrecorded days or invent fares', () {
    const metro = Commute('地铁', 12, 30, 10, cost: 8);
    final rows = <String, dynamic>{
      '2026-12-28': {
        'items': [0, 17],
        'trip': metro.data,
        'plan': const Routine().times,
        'start': '2026-12-28T09:00',
        'end': '2026-12-28T18:00',
      },
      '2026-12-29': {
        'mood': '开心',
        'trip': const Commute('公交', 12, 30, 10).data,
      },
      '2026-12-30': {
        'items': [0, 16],
        'trip': const Commute('居家', 0, 0, 0).data,
      },
      '2026-12-27': {
        'items': [3],
      },
    };
    final w = WeekSummary(rows, DateTime(2027, 1, 1));
    expect(w.monday, DateTime(2026, 12, 28));
    expect(w.logged.length, 3);
    expect(w.fish, 15);
    expect(w.stress, 18);
    expect(w.expense, 8);
    expect(w.costs.length, 1);
    expect(w.travel, 136);
    expect(w.work, 480);
    expect(WeekSummary({}, DateTime.now()).stress, isNull);
    expect(frequent(rows, '2026-12-31').first, 0);
    expect(frequent(rows, '2027-03-01'), isEmpty);
  });
  test(
    'Persisted ranking, details and pressure remain independent of catalog',
    () {
      final snapshot = scoreSnapshot({
        'items': [0, 17],
      });
      final item = JournalEntry('2026-12-24', {
        'items': [3],
        'snapshot': jsonDecode(jsonEncode(snapshot)),
      });
      expect(item.score, 15);
      expect(item.pressure.score, 22);
      expect(item.details.first['name'], contains('刷短视频'));
    },
  );
  testWidgets('Shortcuts explicitly punch only once and handle warm launch', (
    tester,
  ) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? action = 'in';
    int writes = 0;
    Map? row;
    messenger.setMockMethodCallHandler(nativeChannel, (call) async {
      if (call.method == 'takePunch') {
        final v = action;
        action = null;
        return v;
      }
      if (call.method == 'upsertDay') {
        writes++;
        row = (jsonDecode(call.arguments) as Map).values.first;
        return true;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(nativeChannel, null));
    await tester.pumpWidget(
      MaterialApp(theme: moyuTheme(), home: const Home()),
    );
    await tester.pumpAndSettle();
    expect(row?['start'], isNotNull);
    expect(row?['end'], isNull);
    for (final command in ['in', 'out', 'out']) {
      action = command;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      if (command == 'in') expect(writes, 1);
    }
    expect(writes, 2);
    expect(row?['end'], isNotNull);
  });
  testWidgets('Daily deletion requires confirmation and commits once', (
    tester,
  ) async {
    Map? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: moyuTheme(),
        home: DataPage(
          {
            '2026-12-24': {
              'items': [0],
            },
          },
          (data) async {
            saved = data;
          },
        ),
      ),
    );
    for (final label in ['取消', '确认删除']) {
      await tester.tap(find.byTooltip('删除 2026-12-24'));
      await tester.pumpAndSettle();
      expect(saved, isNull);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(saved, isEmpty);
  });
}
