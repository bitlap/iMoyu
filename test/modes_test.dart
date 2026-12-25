import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/models/routine.dart';
import 'package:imoyu/services/native_channel.dart';
import 'package:imoyu/widgets/home/home.dart';
import 'package:imoyu/widgets/settings/screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final date = DateTime(2026, 2, 1);
  DateTime at(int n) => date.add(Duration(hours: n));
  test(
    'Screen windows exclude lunch and respect partial and overnight shifts',
    () {
      expect(workWindows(const Routine(), date, null, null), [
        (at(9), at(12)),
        (at(13), at(18)),
      ]);
      expect(workWindows(const Routine(), date, at(11), at(12)), [
        (at(11), at(12)),
      ]);
      expect(workWindows(const Routine(), date, at(12), at(13)), isEmpty);
      expect(
        workWindows(
          const Routine(begin: 1320, pause: 60, resume: 120, finish: 360),
          date,
          null,
          null,
        ),
        [(at(22), at(25)), (at(26), at(30))],
      );
    },
  );
  const channel = nativeChannel;
  testWidgets(
    'Screen data stays native, denied permission leaves manual option',
    (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'screen');
        expect((call.arguments as List).length, 2);
        return '未授权';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      bool manual = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ScreenPanel(
              const Routine(),
              '2025-01-01',
              null,
              null,
              () => manual = true,
            ),
          ),
        ),
      );
      await tester.tap(find.text('授权并查看系统报告'));
      await tester.pumpAndSettle();
      expect(find.text('未授权'), findsOneWidget);
      await tester.tap(find.text('返回手动记录'));
      expect(manual, isTrue);
    },
  );
  const config = Routine(
    routeMode: '自动',
    city: '上海市',
    home: '示例小区',
    office: '示例园区',
  );
  const route = {
    'mode': '公共交通',
    'km': 11.0,
    'backKm': 12.0,
    'go': 28,
    'back': 30,
  };
  for (final failure in [false, true]) {
    testWidgets('自动估时不会挡住打卡或生成空日记，地图失败=$failure', (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final messenger = tester.binding.defaultBinaryMessenger;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final writes = <String>[];
      final response = Completer<Map?>();
      int requests = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'loadRoutine') return jsonEncode(config.data);
        if (call.method == 'maps') {
          requests++;
          final args = call.arguments as Map;
          expect(args['home'], '上海市 示例小区');
          expect(args['office'], '上海市 示例园区');
          expect(args['mode'], '自动');
          expect(
            int.parse(args['arrival']),
            lessThan(int.parse(args['departure'])),
          );
          return response.future;
        }
        if (call.method == 'upsertDay') {
          writes.add(call.arguments);
          return true;
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(const MaterialApp(home: Home()));
      await tester.pumpAndSettle();
      expect(requests, 1);
      expect(writes, isEmpty);
      expect(find.text('记录本次通勤'), findsNothing);
      await tester.tap(find.text('上班打卡'));
      await tester.pumpAndSettle();
      expect(writes.last, contains('pendingRoute'));
      expect(writes.last, isNot(contains('示例')));
      response.complete(failure ? null : route);
      await tester.pumpAndSettle();
      expect(find.text('下班打卡'), findsOneWidget);
      if (failure) {
        expect(find.textContaining('稍后自动重试'), findsOneWidget);
        expect(writes.last, isNot(contains('"trip"')));
        await tester.pump(const Duration(minutes: 9));
        expect(requests, 1);
      } else {
        expect(find.textContaining('往返约 58 分钟'), findsOneWidget);
        expect(writes.last, contains('公共交通'));
        expect(writes.last, isNot(contains('示例')));
        expect(writes.last, isNot(contains('pendingRoute')));
      }
      await tester.tap(find.text('下班打卡'));
      await tester.pumpAndSettle();
      expect(find.text('已下班'), findsOneWidget);
      expect(requests, 1);
    });
  }

  testWidgets('修改路线后丢弃旧响应，关闭后不再查询', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    tester.view.physicalSize = const Size(410, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final messenger = tester.binding.defaultBinaryMessenger;
    final stale = Completer<Map>();
    int requests = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'loadRoutine') return jsonEncode(config.data);
      if (call.method == 'storeRoutine') return true;
      if (call.method == 'pickPlace') {
        return {'name': '新园区', 'lat': 31.23, 'lon': 121.5, 'address': '上海'};
      }
      if (call.method == 'maps') {
        requests++;
        if (requests == 1) return stale.future;
        expect((call.arguments as Map)['officeLat'], '31.23');
        return {...route, 'go': 11};
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const MaterialApp(home: Home()));
    await tester.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip('打卡设置'));
    expect(find.text('手动估时'), findsNothing);
    expect(find.text('查询往返路线'), findsNothing);
    await tap(find.text('公司地址'));
    await tap(find.text('保存设置'));
    expect(requests, 2);
    stale.complete(route);
    await tester.pumpAndSettle();
    expect(find.textContaining('往返约 41 分钟'), findsOneWidget);
    await tap(find.byTooltip('打卡设置'));
    await tap(find.text('自动通勤'));
    await tap(find.text('保存设置'));
    expect(find.textContaining('往返约'), findsNothing);
    expect(requests, 2);
  });

  testWidgets('居家不发送地点，打卡自动记为居家', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final messenger = tester.binding.defaultBinaryMessenger;
    const profile = Routine(routeMode: '居家', home: '示例小区', office: '示例园区');
    int requests = 0;
    String? saved;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'loadRoutine') return jsonEncode(profile.data);
      if (call.method == 'maps') requests++;
      if (call.method == 'upsertDay') {
        saved = call.arguments;
        return true;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const MaterialApp(home: Home()));
    await tester.pumpAndSettle();
    expect(saved, isNull);
    await tester.ensureVisible(find.text('上班打卡'));
    await tester.tap(find.text('上班打卡'));
    await tester.pumpAndSettle();
    expect(saved, contains('居家'));
    expect(saved, isNot(contains('示例')));
    expect(requests, 0);
  });
}
