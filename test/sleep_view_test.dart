import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:imoyu/main.dart';
import 'package:imoyu/routine.dart';
import 'package:imoyu/style.dart';

void main() {
  testWidgets('授权后展示当天睡眠，查看不会生成日记', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final calls = <String>[];
    final now = DateTime.now();
    int at(int hour) =>
        DateTime(now.year, now.month, now.day, hour).millisecondsSinceEpoch;
    messenger.setMockMethodCallHandler(routineChannel, (call) async {
      calls.add(call.method);
      if (call.method == 'sleepEnabled') return true;
      if (call.method == 'readSleep') {
        return [
          [at(-1), at(7)],
        ];
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(routineChannel, null));
    await tester.pumpWidget(
      MaterialApp(theme: moyuTheme(), home: const Home()),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('23:00 入睡'), findsOneWidget);
    expect(find.textContaining('07:00 醒来'), findsOneWidget);
    expect(find.textContaining('8小时'), findsWidgets);
    expect(calls, isNot(contains('upsertDay')));
    expect(calls, isNot(contains('storeShifts')));
  });
}
