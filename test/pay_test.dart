import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/config/catalog.dart';
import 'package:imoyu/models/routine.dart';
import 'package:imoyu/widgets/home/home.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Salary, time correction and report', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Home()));
    Future<void> press(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byTooltip('记一笔'));
    await tester.pumpAndSettle();
    await press('刷短视频');
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();
    await press('设置工资');
    expect(find.byType(TextFormField), findsOneWidget);
    final rate = 12000 / const Routine().weekdays(DateTime.now()) / 8;
    await tester.enterText(find.byType(TextFormField).first, '12000');
    await tester.pumpAndSettle();
    await press('算算我的身价');
    expect(find.text('¥${(rate / 3).toStringAsFixed(2)}'), findsOneWidget);
    await tester.tap(find.byTooltip('记一笔'));
    await tester.pumpAndSettle();
    await press('约20 分钟 ✎');
    await tester.enterText(find.byType(TextFormField).first, '60');
    await tester.pumpAndSettle();
    await press('确认时长');
    await press('生成摸鱼鉴定书   →');
    expect(find.text('带薪摸鱼  ¥${rate.toStringAsFixed(2)}'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -590));
    await tester.pumpAndSettle();
    expect(find.text('${(rate / 16).toStringAsFixed(1)} 杯'), findsOneWidget);
  });

  testWidgets('Search across categories, then preview privately', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Home()));
    expect(items.length, 64);
    expect(items.where((i) => i.$3 == 0).length, 32);
    expect(items.every((i) => (i.$3 == 0) == (i.$4 == 0)), isTrue);
    await tester.tap(find.byTooltip('记一笔'));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    await tester.enterText(field, '开会');
    await tester.pumpAndSettle();
    expect(find.text('连环开会'), findsOneWidget);
    expect(find.text('开会走神'), findsOneWidget);
    await tester.tap(find.text('开会走神'));
    await tester.pumpAndSettle();
    await tester.enterText(field, '厕所');
    await tester.pumpAndSettle();
    expect(find.text('带薪蹲坑'), findsOneWidget);
    await tester.tap(find.text('生成摸鱼鉴定书   →'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('分享鉴定图   ↗'));
    await tester.pumpAndSettle();
    expect(find.text('开会走神'), findsNothing);
    expect(find.text('5 分钟'), findsOneWidget);
  });
}
