import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/models/day_note.dart';
import 'package:imoyu/services/native_channel.dart';
import 'package:imoyu/widgets/home/home.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('weather codes and paired lines', () {
    expect(skyFor(51), skies[3]);
    expect(skyFor(95), skies[4]);
    expect(skyFor(85), skies[5]);
    expect(dayLine('', '', null, 'fallback'), 'fallback');
    for (final s in skies) {
      for (final m in feelings) {
        expect(dayLine(s, m, 65, ''), isNotEmpty);
      }
    }
  });
  testWidgets('Private day note and report', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const channel = nativeChannel;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'city'
          ? '上海市'
          : call.method == 'upsertDay'
          ? true
          : null,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
      MaterialApp(
        home: Home(
          weather: (city) async {
            expect(city, '上海市');
            return (skies[3], '18°C · 09:00');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('🙂 记心情');
    expect(find.text('下雨'), findsNothing);
    expect(find.text('查天气'), findsNothing);
    expect(find.textContaining('18°C'), findsOneWidget);
    await tap('疲惫');
    expect(find.text('记下今天'), findsNothing);
    await tap('生成摸鱼鉴定书   →');
    expect(find.textContaining('雨点在加班'), findsOneWidget);
    await tap('分享鉴定图   ↗');
    expect(find.textContaining('疲惫'), findsNothing);
    expect(find.textContaining('雨点在加班'), findsNothing);
  });

  testWidgets(
    'Denied location never requests weather, resume restores automatic lookup',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      const channel = nativeChannel;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var denied = true, calls = 0, writes = 0, requests = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'city') {
          calls++;
          if (denied) throw PlatformException(code: 'denied');
          return '南京市';
        }
        if (call.method == 'upsertDay') {
          writes++;
          return true;
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        MaterialApp(
          home: Home(
            weather: (city) async {
              requests++;
              return (skies[0], '13°C · 09:00');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('开启定位'), findsOneWidget);
      expect(find.text('上班打卡'), findsOneWidget);
      expect(requests, 0);
      denied = false;
      for (var i = 0; i < 2; i++) {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('13°C'), findsOneWidget);
      expect(requests, 1);
      expect(calls, 2);
      expect(writes, 0);
    },
  );
}
