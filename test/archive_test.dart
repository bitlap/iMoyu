import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/config/catalog.dart';
import 'package:imoyu/services/journal_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Migrate keys and remove duplicates', () {
    expect(items.map((item) => item.$5).toSet().length, items.length);
    expect(
      decodeActivities({
        'items': [0, 17, 17, -1, 999],
      }).map((i) => items[i].$5),
      ['video', 'emergency'],
    );
    expect(
      decodeActivities({
        'activityKeys': ['coffee', 'missing', 'coffee'],
        'items': [0],
      }).map((i) => items[i].$5),
      ['coffee'],
    );
  });
  test('Unsupported archive blocks saving until reload', () async {
    const channel = MethodChannel('archive-test');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String value = '{"2026-12-25":{"schema":3}}';
    final writes = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'loadShifts') return value;
      writes.add(call.arguments as String);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final store = JournalStore(channel: channel);
    await expectLater(store.load(), throwsFormatException);
    await expectLater(store.write({}), throwsStateError);
    expect(writes, isEmpty);
    value = '{}';
    await store.load();
    await Future.wait([
      store.write({'n': 1}),
      store.write({'n': 2}),
    ]);
    expect(writes, ['{"n":1}', '{"n":2}']);
  });
}
