import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/models/routine.dart';
import 'package:imoyu/services/native_channel.dart';
import 'package:imoyu/widgets/home/home.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  DateTime at(int h, [int m = 0]) => DateTime(2026, 12, 25, h, m);
  const r = Routine();
  test('同名不同坐标可以通勤，同坐标不同名不能通勤', () {
    const a = (lat: 31.21, lon: 121.43, address: '甲路');
    const b = (lat: 31.25, lon: 121.43, address: '乙路');
    const config = Routine(
      routeMode: '自动',
      home: '园区',
      office: '园区',
      homePoint: a,
      officePoint: b,
    );
    expect(Routine.read(config.data).routeKey, config.routeKey);
    expect(config.autoRoute, isTrue);
    expect(config.times, isNot(contains('homePoint')));
    final same = Routine.read({
      ...config.data,
      'office': '另一个名称',
      'officePoint': a.data,
    });
    expect(same.autoRoute, isFalse);
    expect(readPoint({...a.data, 'lat': 91}), isNull);
    expect(readPoint({...b.data, 'lon': double.nan}), isNull);
  });
  test('Partial lunch, no lunch and shift validation', () {
    expect(r.net, 480);
    expect(r.rest(at(12, 30), at(17)), 30);
    expect(r.rest(at(8), at(12, 17)), 17);
    expect(r.rest(at(13), at(18)), 0);
    expect(const Routine(lunch: false).rest(at(8), at(20)), 0);
    expect(const Routine(pause: 810).valid, isFalse);
  });
  test(
    'Fill missing punches without replacing actuals or creating future entries',
    () {
      expect(r.fill(at(0), at(8), null, null), (null, null));
      expect(r.fill(at(0), at(17), null, null), (at(9), null));
      expect(r.fill(at(0), at(19), null, null), (at(9), at(18)));
      expect(r.fill(at(0), at(19), at(10), null), (at(10), at(18)));
      expect(r.fill(at(0), at(20), at(19), null), (at(19), null));
    },
  );
  test('Overnight lunch and next-day punch', () {
    const night = Routine(begin: 1320, pause: 120, resume: 150, finish: 360);
    expect(night.valid, isTrue);
    expect(night.rest(at(22), at(30)), 30);
    expect(night.fill(at(0), at(31), at(22), null), (at(22), at(30)));
  });
  testWidgets(
    'Private profile separate from punch records and reversible punches',
    (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      String? profile, shifts;
      const channel = nativeChannel;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'pickPlace':
            final home = (call.arguments as Map)['title'] == '居住地址';
            return {
              'name': home ? '示例小区' : '示例园区',
              'lat': home ? 31.1 : 31.2,
              'lon': 121.4,
              'address': '',
            };
          case 'loadRoutine':
            return profile;
          case 'storeRoutine':
            profile = call.arguments as String;
            return true;
          case 'loadShifts':
            return shifts;
          case 'upsertDay':
            shifts = call.arguments as String;
            return true;
          default:
            return null;
        }
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      Future<void> tap(Finder f) async {
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(const MaterialApp(home: Home()));
      await tester.pumpAndSettle();
      await tap(find.byTooltip('打卡设置'));
      await tap(find.text('自动通勤'));
      await tap(find.text('居住地址'));
      await tap(find.text('公司地址'));
      await tap(find.text('保存设置'));
      expect(profile, contains('示例园区'));
      expect(profile, contains('homePoint'));
      expect(shifts, isNull);
      await tap(find.text('上班打卡'));
      expect(shifts, isNot(contains('homePoint')));
      await tap(find.text('撤销'));
      expect(find.text('上班打卡'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(const MaterialApp(home: Home()));
      await tester.pumpAndSettle();
      await tap(find.byTooltip('打卡设置'));
      expect(find.text('示例小区'), findsOneWidget);
    },
  );
}
