import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/models/routine.dart';
import 'package:imoyu/services/native_channel.dart';
import 'package:imoyu/widgets/common/style.dart';
import 'package:imoyu/widgets/home/home.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Defaults, round trip and weekday time changes', () {
    const old = Routine();
    expect(Routine.read(old.times).reminders.enabled, isFalse);
    const both = Reminders(arrival: true, departure: true);
    const r = Routine(reminders: both);
    final plan = Routine.read(jsonDecode(jsonEncode(r.data))).reminders;
    expect(plan.requests(r), hasLength(10));
    expect(plan.requests(r).map((e) => e['id']).toSet(), hasLength(10));
    expect(plan.preview(r, true), '08:50');
    expect(plan.preview(r, false), '17:55');
    expect(plan.preview(const Routine(begin: 600), true), '09:50');
    expect(plan.change(first: true, on: false).requests(r), hasLength(5));
    expect(plan.change(first: true, lead: 0).preview(r, true), '09:00');
    expect(r.times.containsKey('reminders'), isFalse);
  });
  test('Notifications wrap before Monday and after Sunday night shifts', () {
    const a = Reminders(arrival: true, departure: true, days: {1});
    const early = Routine(begin: 5, finish: 600, lunch: false);
    expect(a.preview(early, true), '前一天 23:55');
    expect(a.requests(early).first['weekday'], 1);
    const night = Routine(begin: 1320, finish: 360, lunch: false);
    final b = a.change(repeat: {7});
    expect(b.preview(night, false), '次日 05:55');
    expect(b.requests(night).last['weekday'], 2);
    expect(b.requests(night).first['weekday'], 1);
    expect(
      b
          .change(first: false, lead: 15)
          .preview(const Routine(begin: 1320, finish: 10, lunch: false), false),
      '23:55',
    );
  });
  for (final denied in [false, true]) {
    testWidgets('Save and cancel, denied=$denied', (tester) async {
      tester.view.physicalSize = const Size(375, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final plans = <List>[];
      int prompts = 0;
      String? saved;
      messenger.setMockMethodCallHandler(nativeChannel, (call) async {
        switch (call.method) {
          case 'loadRoutine':
            return saved;
          case 'storeRoutine':
            saved = call.arguments as String;
            return true;
          case 'authorizeNotifications':
            prompts++;
            return denied ? 'denied' : 'allowed';
          case 'notificationStatus':
            return 'unknown';
          case 'scheduleReminders':
            plans.add(call.arguments as List);
            return 'ok';
          default:
            return null;
        }
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(nativeChannel, null),
      );
      await tester.pumpWidget(
        MaterialApp(theme: moyuTheme(), home: const Home()),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String name) async {
        await tester.tap(find.text(name).first);
        await tester.pumpAndSettle();
      }

      await tap('我的');
      await tap('打卡提醒');
      expect(prompts, 0);
      await tap('上班提醒');
      if (denied) {
        expect(find.textContaining('前往系统设置'), findsOneWidget);
        expect(find.text('08:50'), findsNothing);
        expect(plans, isEmpty);
        return;
      }
      await tap('下班提醒');
      await tap('提前 10 分钟');
      await tester.enterText(find.byType(TextField).last, '181');
      await tap('确定');
      expect(find.textContaining('请填写'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, '23');
      await tap('确定');
      expect(find.text('08:37'), findsOneWidget);
      await tap('六');
      await tap('保存提醒');
      expect(plans.single, hasLength(12));
      expect(plans.single.first['minute'], 37);
      expect(jsonDecode(saved!)['reminders']['beforeStart'], 23);
      await tap('打卡提醒');
      await tap('上班提醒');
      await tap('下班提醒');
      await tap('保存提醒');
      expect(plans.last, isEmpty);
    });
  }
}
