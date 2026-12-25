import 'package:imoyu/config/features.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/widgets/common/style.dart';
import 'package:imoyu/widgets/home/home.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final reduced in [false, true]) {
    testWidgets('Compact navigation, reduced motion $reduced', (tester) async {
      tester.view.physicalSize = const Size(375, 667);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: moyuTheme(),
          home: MediaQuery(
            data: MediaQueryData.fromView(tester.view)
                .copyWith(disableAnimations: reduced),
            child: const Home(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('摸鱼鱼'), findsOneWidget);
      expect(
        Motion.timing(tester.element(find.byType(Home))),
        reduced ? Duration.zero : const Duration(milliseconds: 180),
      );
      expect(
        find.text('用量'),
        screenTimeEnabled ? findsOneWidget : findsNothing,
      );
      for (final label in [if (screenTimeEnabled) '用量', '日历', '我的', '今日']) {
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
        if (!screenTimeEnabled) expect(find.text('屏幕使用时间'), findsNothing);
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byTooltip('记一笔'));
      await tester.pumpAndSettle();
      expect(find.byType(ChoiceBar), findsOneWidget);
      expect(
        tester.widget<AnimatedAlign>(find.byType(AnimatedAlign).first).duration,
        reduced ? Duration.zero : const Duration(milliseconds: 180),
      );
      await tester.tap(find.textContaining('牛马时刻').first);
      await tester.pumpAndSettle();
      expect(find.text('连环开会'), findsOneWidget);
    });
  }
}
