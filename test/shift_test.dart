import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/services/native_channel.dart';
import 'package:imoyu/widgets/home/home.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const channel = nativeChannel;
  testWidgets('City, punches, local restore and privacy', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? disk;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'loadShifts') return disk;
      if (call.method == 'upsertDay' || call.method == 'storeShifts') {
        disk = call.arguments as String;
        return true;
      }
      if (call.method == 'city') return '上海市';
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Future<void> tap(String v) async {
      await tester.tap(find.text(v));
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(
      MaterialApp(home: Home(weather: (_) async => ('🌤️ 多云', '22°C · 09:00'))),
    );
    await tester.pumpAndSettle();
    expect(find.text('上海市'), findsOneWidget);
    await tap('上班打卡');
    await tap('下班打卡');
    expect(disk, contains('上海市'));
    expect(disk, isNot(contains('salary')));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(home: Home(weather: (_) async => ('🌤️ 多云', '22°C · 09:00'))),
    );
    await tester.pumpAndSettle();
    expect(find.text('已下班'), findsOneWidget);
    expect(find.text('上海市'), findsOneWidget);
    await tap('生成摸鱼鉴定书   →');
    await tap('分享鉴定图   ↗');
    expect(find.textContaining('📍 上海市'), findsNothing);
    await tap('展示城市 · 上海市');
    expect(find.textContaining('📍 上海市'), findsOneWidget);
    final now = DateTime.now(), mid = DateTime(now.year, now.month, now.day);
    final prev = mid.subtract(const Duration(minutes: 1));
    disk = jsonEncode({
      prev.toIso8601String().substring(0, 10): {
        'start': prev.toIso8601String(),
        'end': mid.toIso8601String(),
        'items': [],
        'city': '杭州',
      },
    });
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(home: Home(weather: (_) async => ('🌤️ 多云', '22°C · 09:00'))),
    );
    await tester.pumpAndSettle();
    expect(find.text('杭州'), findsOneWidget);
    expect(find.text('下班 次日 00:00'), findsOneWidget);
  });
}
