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
  testWidgets('打卡设置跳转提醒页，返回取消，完成后随作息一起保存', (tester) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final messenger = tester.binding.defaultBinaryMessenger;
    final saves = <Map>[];
    final plans = <List>[];
    messenger.setMockMethodCallHandler(nativeChannel, (call) async {
      switch (call.method) {
        case 'storeRoutine':
          saves.add(jsonDecode(call.arguments as String));
          return true;
        case 'authorizeNotifications':
        case 'notificationStatus':
          return 'allowed';
        case 'scheduleReminders':
          plans.add(call.arguments as List);
          return 'ok';
        default:
          return null;
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(nativeChannel, null));
    await tester.pumpWidget(
      MaterialApp(theme: moyuTheme(), home: const Home()),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      final target = find.text(text).first;
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap('我的');
    await tap('打卡设置');
    await tap('自动扣除午休');
    await tap('打卡提醒');
    expect(find.text('打卡设置'), findsNothing);
    await tap('下班提醒');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.textContaining('未开启 ·'), findsOneWidget);
    await tap('打卡提醒');
    await tap('上班提醒');
    await tap('完成');
    expect(find.text('上班 08:50'), findsOneWidget);
    expect(saves, isEmpty);
    expect(plans, isEmpty);
    await tap('保存设置');
    expect(saves.single['lunch'], isFalse);
    expect(saves.single['reminders']['arrival'], isTrue);
    expect(plans.single, hasLength(5));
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
