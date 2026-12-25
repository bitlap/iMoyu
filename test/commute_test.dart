import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/models/commute.dart';
import 'package:imoyu/models/journal_entry.dart';
import 'package:imoyu/models/routine.dart';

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
  test('只在明确开启自动通勤后允许地图查询，旧版设置默认不发送地址', () {
    const legacy = Routine(commute: subway, home: '甲', office: '乙');
    expect(Routine.read(legacy.data).autoRoute, isFalse);
    expect(const Routine(routeMode: '居家').autoRoute, isFalse);
    expect(
      const Routine(routeMode: '自动', home: 'A', office: 'A').autoRoute,
      isFalse,
    );
    const configured = Routine(routeMode: '自动', home: 'A', office: 'B');
    expect(Routine.read(configured.data).autoRoute, isTrue);
    expect(configured.times.containsKey('routeMode'), isFalse);
    expect(configured.weekdays(DateTime(2026, 12)), 23);
    expect(configured.weekdays(DateTime(2024, 2)), 21);
  });

  test('临近下班刷新只替换回程，保留早上的去程与里程', () {
    const morning = Commute('地铁', 11, 1, 0, mapGo: 28, mapBack: 30, backKm: 12);
    const evening = Commute('地铁', 12, 1, 0, mapGo: 36, mapBack: 41, backKm: 13);
    final saved = Commute.read(morning.withReturnFrom(evening).data)!;
    expect(saved.go, 28);
    expect(saved.back, 41);
    expect(saved.km, 11);
    expect(saved.backKm, 13);
    expect(saved.data, isNot(contains('speed')));
  });
}
