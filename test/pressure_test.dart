import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/config/catalog.dart';
import 'package:imoyu/models/pressure.dart';

void main() {
  test('Every work state has a rule; fish never count', () {
    expect(
      factors.keys.toSet(),
      items.where((e) => e.$3 == 0).map((e) => e.$2).toSet(),
    );
    expect(
      Pressure(items.where((e) => e.$3 > 0).map((e) => e.$2)).score,
      isNull,
    );
    expect(Pressure(['收到表扬']).score, 0);
  });
  test('No duplicates, no offset, group cap, overall cap', () {
    expect(Pressure(['临时救火', '临时救火', '准点下班']).score, 22);
    expect(Pressure(['临时救火', '反复改稿', '需求又变了']).score, 35);
    expect(Pressure(factors.keys).score, 100);
    final sample = Pressure(['临时救火', '被迫加班', '连环开会', '电量告急']);
    expect(sample.score, 78);
    expect(sample.level, '很高');
    expect(sample.top, 2);
  });
}
