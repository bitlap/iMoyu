import 'package:imoyu/config/catalog.dart';
import 'package:imoyu/models/commute.dart';
import 'package:imoyu/models/pressure.dart';
import 'package:imoyu/models/routine.dart';

String jokeFor(Iterable<int> chosen) {
  const jokes = {
    '反复改稿': '文件名叫最终版，续集已经拍到第八部。',
    '喜提黑锅': '工资按月发，锅倒是现点现背。',
    '老板画饼': '今天的饼够大，可惜外卖不收。',
    '临时救火': '工资里没写消防员，今天又出警了。',
    '连环开会': '会上最大的共识，是下次再开个会。',
    '被迫加班': '下班时间到了，老板的灵感也到了。',
    '准点下班': '打卡机刚到点，你已经在电梯里了。',
    '带薪蹲坑': '人在格子间，钱在慢慢涨。',
    '偷偷改简历': '用这份工作的时间，给下份工作投个资。',
    '电量告急': '手机还有两格，你先开了省电模式。',
  };
  for (final i in chosen.toList().reversed) {
    final line = jokes[items[i].$2];
    if (line != null) return line;
  }
  return '';
}

(String, String) rankFor(int score) {
  final level = score == 0
      ? 0
      : score < 20
      ? 1
      : score < 40
      ? 2
      : score < 60
      ? 3
      : score < 80
      ? 4
      : 5;
  final rank = ['全勤小黄牛', '摸鱼见习生', '工位养鱼人', '带薪冲浪手', '深海潜水员', '鱼塘承包商'][level];
  final quote = [
    '鱼塘风平浪静，你在工位乘风破浪。',
    '刚碰到鱼尾巴，工作消息就响了。',
    '工位只有一平米，也能养出一片海。',
    '键盘敲得很响，浪花打得更响。',
    '头像还亮着，本人已下潜两千米。',
    '别人上班打卡，你上班开渔场。',
  ][level];
  return (rank, quote);
}

String dayKey(DateTime date) => date.toIso8601String().substring(0, 10);

Map<String, dynamic> scoreSnapshot(Map raw) {
  final ids = decodeActivities(raw);
  final pressure = Pressure(ids.map((i) => items[i].$2));
  final score = ids.isEmpty ? null : fishScore(ids);
  return {
    'version': 1,
    'score': score,
    'rank': score == null ? '打工日记' : rankFor(score).$1,
    'pressure': pressure.score,
    'parts': pressure.parts,
    'sources': pressure.names,
    'positives': pressure.positives,
    'details': [
      for (final i in ids)
        {
          'name': '${items[i].$1}  ${items[i].$2}',
          'fish': items[i].$3 > 0,
          'value': items[i].$3 > 0
              ? '摸鱼 +${items[i].$3}'
              : (factors[items[i].$2]?.$2 ?? 0) == 0
              ? '今日好事'
              : '压力 +${factors[items[i].$2]!.$2}',
        },
    ],
  };
}

class JournalEntry {
  final String day;
  final Map raw;
  JournalEntry(this.day, this.raw);
  late final ids = decodeActivities(raw);
  String get mood => raw['mood'] ?? '';
  String get sky => raw['sky'] ?? '';
  DateTime? get start => DateTime.tryParse(raw['start'] ?? '');
  DateTime? get end => DateTime.tryParse(raw['end'] ?? '');
  late final trip = Commute.read(raw["trip"]);
  bool get hasData =>
      trip != null ||
      ids.isNotEmpty ||
      (raw["snapshot"]?["score"] != null) ||
      mood.isNotEmpty ||
      (sky.isNotEmpty && raw["weatherAuto"] != true) ||
      start != null ||
      end != null;
  late final Map snapshot = raw['snapshot'] ?? scoreSnapshot(raw);
  int? get score => snapshot['score'];
  String get rank => snapshot['rank'];
  List get details => snapshot['details'];
  int get minutes =>
      raw['totalMinutes'] ??
      raw['minutes'] ??
      ids.fold<int>(0, (s, i) => s + items[i].$4).clamp(0, 480);
  late final pressure = Pressure.fromSnapshot(snapshot);
}

extension WorkDay on JournalEntry {
  int? get shift {
    final a = start, b = end;
    if (a == null || b == null || !b.isAfter(a)) return null;
    final length = b.difference(a).inMinutes;
    return length > 0 && length <= 1440 ? length : null;
  }

  Routine? get schedule =>
      raw['plan'] == null ? null : Routine.read(raw['plan']);
  int? get worked {
    final length = shift, r = schedule;
    if (length == null || r == null || !r.valid) return null;
    return length - r.rest(start!, end!);
  }
}
