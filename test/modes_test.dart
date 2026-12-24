import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:imoyu/screen.dart';
import 'package:imoyu/routine.dart';
import 'package:imoyu/commute.dart';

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
  const channel = MethodChannel('moyu/poster');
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
  testWidgets(
    'Map lookup is explicit and directional and supports manual fallback',
    (tester) async {
      tester.view.physicalSize = const Size(410, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      int requests = 0;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'maps');
        requests++;
        return {
          'km': 11.0,
          'backKm': 12.0,
          'go': 28,
          'back': 30,
          'from': 'A',
          'to': 'B',
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        const MaterialApp(
          home: CommuteEditor(null, 540, 1080, home: 'A', office: 'B'),
        ),
      );
      await tester.tap(find.text('地图自动估时'));
      await tester.pumpAndSettle();
      expect(requests, 0);
      await tester.tap(find.text('查询往返路线'));
      await tester.pumpAndSettle();
      expect(requests, 1);
      expect(find.textContaining('往返约 58 分钟'), findsOneWidget);
      await tester.tap(find.text('手动估时'));
      await tester.pumpAndSettle();
      expect(find.text('平均速度'), findsOneWidget);
    },
  );
}
