import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/models/journal_entry.dart';
import 'package:imoyu/widgets/journal/calendar.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Missing scores differ from zero, old rows keep manual minutes', () {
    final note = JournalEntry('2026-01-01', {'mood': '😌 平静'});
    expect(note.hasData, isTrue);
    expect(note.score, isNull);
    expect(note.pressure.score, isNull);
    final work = JournalEntry('2026-01-02', {
      'items': [17],
    });
    expect(work.score, 0);
    expect(work.pressure.score, 22);
    expect(
      JournalEntry('2026-01-03', {
        'items': [0, 1],
        'minutes': 13,
      }).minutes,
      13,
    );
    expect(JournalEntry('2026-01-04', {'city': '上海市'}).hasData, isFalse);
  });
  testWidgets('Month navigation, pressure and day details', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    final prev = DateTime(
      now.year,
      now.month - 1,
      1,
    ).toIso8601String().substring(0, 10);
    final data = {
      prev: {
        'mood': '🫠 疲惫',
        'sky': '🌧️ 下雨',
        'items': [0, 1, 2, 4, 5, 16, 17, 19, 29],
        'start': '${prev}T09:12',
        'end': '${prev}T18:42',
      },
    };
    await tester.pumpWidget(MaterialApp(home: JournalCalendar(data)));
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip('上个月'));
    expect(find.text('43'), findsNWidgets(2));
    await tap(find.text('工作压力'));
    expect(find.text('78'), findsNWidgets(2));
    await tap(find.byKey(ValueKey('date-$prev')));
    expect(find.text('带薪冲浪手'), findsOneWidget);
    expect(find.textContaining('雨点在加班'), findsOneWidget);
    expect(find.text('9小时30分'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(find.text('本月'));
    expect(find.text('0 天'), findsOneWidget);
  });
}
