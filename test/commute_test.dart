import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:imoyu/commute.dart';
import 'package:imoyu/routine.dart';
import 'package:imoyu/main.dart';

void main() {
  const subway = Commute('地铁', 12, 30, 10);
  test('travel estimate, shift, profile compatibility', () {
    expect(subway.go, 34);
    expect(subway.total, 68);
    expect(subway.leave(540), '08:26');
    expect(subway.arrive(1080), '18:34');
    expect(subway.leave(30), '前一天 23:56');
    expect(subway.arrive(1430), '次日 00:24');
    const r = Routine(commute: subway, home: 'private address');
    expect(Routine.read(r.data).commute!.total, 68);
    expect(Routine.read(r.times).commute, isNull);
    expect(subway.data.toString(), isNot(contains('private address')));
  });
  test('Daily overrides survive history without changing defaults', () {
    const adjusted = Commute('地铁', 12, 30, 10, outbound: 41);
    expect(adjusted.total, 75);
    expect(adjusted.estimated, true);
    final saved = JournalEntry('2026-12-24', {'trip': adjusted.data});
    expect(saved.trip!.go, 41);
    expect(saved.trip!.back, 34);
    expect(subway.total, 68);
    expect(const Commute('居家', 0, 0, 0).total, 0);
    expect(const Commute('地铁', 12, 30, 10, outbound: 0, inbound: 37).total, 37);
  });
  testWidgets('Mode switching and edits refresh the estimate', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: CommuteEditor(subway, 540, 1080, daily: true)),
    );
    expect(find.textContaining('往返约 68 分钟'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -240));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(4), '41');
    await tester.drag(find.byType(ListView), const Offset(0, 380));
    await tester.pumpAndSettle();
    expect(find.textContaining('往返约 75 分钟'), findsOneWidget);
    await tester.tap(find.text('居家'));
    await tester.pumpAndSettle();
    expect(find.textContaining('居家办公'), findsOneWidget);
  });
}
