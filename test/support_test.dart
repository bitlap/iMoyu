import 'package:flutter/services.dart' show MethodCall;
import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/widgets/common/style.dart';
import 'package:imoyu/widgets/settings/support.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Review link accepts only this bundle and a positive numeric id', () {
    const id = 'org.bitlap.moyuyu';
    final rows = [
      {'bundleId': 'org.bitlap.assets', 'trackId': 111},
      {'bundleId': id, 'trackId': -1},
    ];
    expect(Support.matchingId({'results': rows}, id), isNull);
    rows.add({'bundleId': id, 'trackId': 222});
    expect(Support.matchingId({'results': rows}, id), '222');
    expect(Support.matchingId({'results': []}, id), isNull);
  });
  testWidgets('About reads bundle metadata and opens a local privacy page', (
    tester,
  ) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      Support.channel,
      (call) async =>
          call.method == 'appInfo' ? {'version': '2.1.0 (5)'} : null,
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(Support.channel, null),
    );
    await tester.pumpWidget(
      MaterialApp(theme: moyuTheme(), home: const AboutMoyu()),
    );
    await tester.pumpAndSettle();
    expect(find.text('版本 2.1.0 (5)'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('给我们评分'), 200);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.textContaining('开发者'), findsNothing);
    expect(find.text('意见反馈'), findsOneWidget);
    await tester.ensureVisible(find.text('隐私政策'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('隐私政策'));
    await tester.pumpAndSettle();
    expect(find.text('管理系统权限'), findsOneWidget);
    expect(find.text('日记与工资'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('删除数据'), 250);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.textContaining('开发者'), findsNothing);
    expect(find.text(Support.email), findsNothing);
  });
  testWidgets(
    'No listing leads to feedback without launching an external app',
    (tester) async {
      tester.view.physicalSize = const Size(375, 667);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: moyuTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => reviewMoyu(context, lookup: () async => null),
                child: const Text('评分'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('评分'));
      await tester.pumpAndSettle();
      expect(find.textContaining('暂未找到'), findsOneWidget);
      await tester.tap(find.text('意见反馈'));
      await tester.pumpAndSettle();
      expect(find.text(Support.email), findsOneWidget);
      expect(find.byTooltip('复制微信号'), findsOneWidget);
    },
  );
  testWidgets('Store entry opens write-review using the matched app number', (
    tester,
  ) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(Support.channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(Support.channel, null),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: moyuTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => reviewMoyu(context, lookup: () async => '321'),
              child: const Text('评分'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('评分'));
    await tester.pumpAndSettle();
    expect(calls.single.method, 'writeReview');
    expect(calls.single.arguments, '321');
  });
}
