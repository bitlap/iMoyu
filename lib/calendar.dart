part of 'main.dart';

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

String _id(DateTime date) => date.toIso8601String().substring(0, 10);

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

void openEntry(
  BuildContext context,
  JournalEntry entry,
  Map<String, dynamic> records,
) => Navigator.push(
  context,
  MaterialPageRoute(builder: (_) => _EntryPage(entry, records)),
);

class JournalCalendar extends StatefulWidget {
  final Map<String, dynamic> records;
  const JournalCalendar(this.records, {super.key});
  @override
  State<JournalCalendar> createState() => _CalendarState();
}

class _CalendarState extends State<JournalCalendar> {
  final now = DateTime.now();
  late DateTime month = DateTime(now.year, now.month);
  bool stress = false;
  void move(int delta) {
    final dest = DateTime(month.year, month.month + delta);
    if (dest.isAfter(now)) return;
    setState(() => month = dest);
  }

  @override
  Widget build(BuildContext context) {
    final days = DateTime(month.year, month.month + 1, 0).day;
    final byDate = <int, JournalEntry>{};
    for (int i = 1; i <= days; i++) {
      final k = _id(DateTime(month.year, month.month, i));
      final e = JournalEntry(k, widget.records[k] ?? {});
      if (e.hasData) byDate[i] = e;
    }
    final values = byDate.values;
    final trips = values
        .where((e) => e.end != null)
        .map((e) => e.trip)
        .whereType<Commute>()
        .where((t) => !t.remote)
        .toList();
    final current = now.year == month.year && now.month == month.month;
    String avg(Iterable<int?> xs) {
      final ns = xs.whereType<int>().toList();
      return ns.isEmpty
          ? '—'
          : (ns.reduce((a, b) => a + b) / ns.length).toStringAsFixed(0);
    }

    Widget stat(String label, String value) => Expanded(
      child: Column(
        children: [
          t(value, 23, w: FontWeight.w900),
          t(label, 12, color: grey),
        ],
      ),
    );
    Widget cell(int d) {
      if (d < 1 || d > days) return const SizedBox.shrink();
      final entry = byDate[d],
          today = current && d == now.day,
          future = current && d > now.day;
      final number = stress ? entry?.pressure.score : entry?.score;
      final face = entry?.mood.split(' ').first ?? '';
      final color = stress ? coral : blue;
      return Semantics(
        label: '${month.month}月$d日 ${entry?.mood ?? ""}',
        button: entry != null,
        child: InkWell(
          key: ValueKey('date-${_id(DateTime(month.year, month.month, d))}'),
          borderRadius: BorderRadius.circular(13),
          onTap: future
              ? null
              : () {
                  if (entry != null) {
                    openEntry(context, entry, widget.records);
                    return;
                  }
                  ScaffoldMessenger.of(context)
                    ..clearSnackBars()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          today
                              ? '今天还没有记录，回首页记下心情吧。'
                              : '${month.month}月$d日没有记录',
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                },
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: today ? Border.all(color: blue, width: 1.6) : null,
              color: entry == null
                  ? Colors.transparent
                  : color.withValues(alpha: 0.045 + (number ?? 0) * 0.0012),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topCenter,
              child: Column(
                children: [
                  const SizedBox(height: 5),
                  t(
                    '$d',
                    13,
                    color: today
                        ? blue
                        : future
                        ? disabledInk
                        : ink,
                  ),
                  if (entry != null) ...[
                    if (face.isNotEmpty)
                      t(face, 21)
                    else
                      const SizedBox(
                        height: 27,
                        child: Icon(
                          Icons.bookmark_rounded,
                          size: 16,
                          color: grey,
                        ),
                      ),
                    t(
                      number?.toString() ?? '—',
                      12,
                      color: color,
                      w: FontWeight.w800,
                    ),
                    const SizedBox(height: 4),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: paper,
        title: t('心情日历', 26, w: FontWeight.w800),
        titleSpacing: Layout.edge,
        centerTitle: false,
        actions: [
          TextButton(
            onPressed: () =>
                setState(() => month = DateTime(now.year, now.month)),
            child: t('本月', 14, color: blue),
          ),
        ],
      ),
      body: SafeArea(
        child: GestureDetector(
          onHorizontalDragEnd: (e) {
            final v = e.primaryVelocity ?? 0;
            if (v.abs() > 90) move(v < 0 ? 1 : -1);
          },
          child: ListView(
            padding: Layout.page,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: '上个月',
                    onPressed: () => move(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Center(
                      child: t(
                        '${month.year} 年 ${month.month} 月',
                        21,
                        w: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '下个月',
                    onPressed: current ? null : () => move(1),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                decoration: box(skyBlue),
                padding: const EdgeInsets.symmetric(vertical: 15),
                child: Row(
                  children: [
                    stat('记录天数', '${values.length} 天'),
                    stat('平均摸鱼分', avg(values.map((e) => e.score))),
                    stat('平均压力分', avg(values.map((e) => e.pressure.score))),
                  ],
                ),
              ),
              if (trips.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Center(
                    child: t(
                      '通勤 ${trips.length} 天 · 合计${trips.any((e) => e.estimated) ? "约" : ""}${durationText(trips.fold<int>(0, (s, e) => s + e.total))}',
                      13,
                      color: grey,
                    ),
                  ),
                ),
              const SizedBox(height: Layout.gap),
              ChoiceBar(
                '摸鱼指数',
                '工作压力',
                stress,
                (v) => setState(() => stress = v),
              ),
              const SizedBox(height: Layout.gap),
              Container(
                decoration: box(Colors.white),
                padding: const EdgeInsets.fromLTRB(9, 14, 9, 14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        for (final w in '一二三四五六日'.split(''))
                          Expanded(
                            child: Center(child: t(w, 13, color: grey)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    GridView.count(
                      crossAxisCount: 7,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisExtent: 69,
                      mainAxisSpacing: 3,
                      crossAxisSpacing: 3,
                      children: [
                        for (int i = 1 - month.weekday + 1; i <= days; i++)
                          cell(i),
                      ],
                    ),
                    const Divider(height: 22),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Icon(
                          Icons.bookmark_rounded,
                          size: 15,
                          color: grey,
                        ),
                        t(' 未填心情     — 未评分     绿框 今天', 12, color: grey),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 13),
              Center(
                child: t(
                  values.isEmpty
                      ? '本月还没有记录，记下心情后会显示在这里。'
                      : '点日期看详情 · 平均分只统计有对应评分的日期',
                  12,
                  color: grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EntryPage extends StatelessWidget {
  final JournalEntry e;
  final Map<String, dynamic> records;
  const _EntryPage(this.e, this.records);
  @override
  Widget build(BuildContext context) {
    final d = DateTime.parse(e.day),
        p = e.pressure,
        start = e.start,
        end = e.end;
    String hm(DateTime? v) => v == null
        ? '未打卡'
        : '${_id(v) == e.day ? "" : "次日 "}${v.toIso8601String().substring(11, 16)}';
    final elapsed = start == null || end == null
        ? null
        : end.difference(start).inMinutes;
    final rest = elapsed == null || e.raw['plan'] == null
        ? null
        : Routine.read(e.raw['plan']).rest(start!, end!);
    Widget group(String title, List<Widget> lines) => Container(
      margin: const EdgeInsets.only(top: 12),
      decoration: box(Colors.white),
      padding: Layout.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          t(title, 17, w: FontWeight.w800),
          const SizedBox(height: 8),
          ...lines,
        ],
      ),
    );
    Widget pair(String label, String data, {Color color = ink}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: t(label, 14)),
          Flexible(child: t(data, 14, color: color)),
        ],
      ),
    );
    final notes = [
      e.mood,
      e.sky,
      e.raw['weatherInfo'] ?? '',
      e.raw['city'] ?? '',
    ].where((v) => v != '').join('   ');
    return Scaffold(
      appBar: AppBar(
        title: t(
          '${d.year}年${d.month}月${d.day}日  周${"一二三四五六日"[d.weekday - 1]}',
          18,
        ),
        centerTitle: true,
        backgroundColor: paper,
      ),
      body: SafeArea(
        child: ListView(
          padding: Layout.page,
          children: [
            Container(
              decoration: box(skyBlue),
              padding: Layout.inset,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (notes.isNotEmpty) t(notes, 15),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            t(e.rank, 23, w: FontWeight.w900),
                            const SizedBox(height: 5),
                            t(
                              '摸鱼指数   ${e.score == null ? "未评分" : "${e.score} / 100"}',
                              14,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 110,
                        height: 100,
                        child: FittedBox(
                          child: CustomPaint(
                            size: const Size(168, 140),
                            painter: Fish(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  _ReviewText(DayReview(e, records: records)),
                ],
              ),
            ),
            _SleepCard(
              e.day,
              start,
              history: true,
              commute: e.trip,
              mood: e.mood,
              pressure: p.score,
            ),
            if (p.score != null)
              group('工作压力  ·  ${p.score} 分   ${p.level}', [
                for (int i = 0; i < 4; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        t(Pressure.labels[i], 14),
                        const SizedBox(width: 12),
                        Expanded(
                          child: LinearProgressIndicator(
                            value: p.parts[i] / 35,
                            color: pressureColors[i],
                            backgroundColor: paper,
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(width: 10),
                        t('${p.parts[i]}', 14),
                      ],
                    ),
                  ),
                if (p.score! > 0) ...[
                  const Divider(height: 22),
                  t('主要压力源 · ${p.names[p.top].join("、")}', 14),
                ],
                if (p.positives.isNotEmpty)
                  t('好事 · ${p.positives.join("、")}', 14),
              ]),
            if (start != null || end != null)
              group('打卡记录', [
                pair('上班  ${hm(start)}', '下班  ${hm(end)}'),
                if (elapsed != null) pair('在岗时长', durationText(elapsed)),
                if (rest != null) pair('净工时', durationText(elapsed! - rest)),
              ]),
            if (e.trip case final Commute c)
              group(c.summary, [
                if (!c.remote) ...[
                  if (c.km > 0)
                    pair(
                      c.mapped ? '地图去程 / 回程' : '单程路线',
                      c.mapped
                          ? '${c.km.toStringAsFixed(1)} / ${c.backKm?.toStringAsFixed(1)} 公里'
                          : '${c.km} 公里',
                    ),
                  pair('上班', '${c.outbound == null ? "约 " : ""}${c.go} 分钟'),
                  pair('下班', '${c.inbound == null ? "约 " : ""}${c.back} 分钟'),
                ],
                if (elapsed != null)
                  pair('在岗含休息 + 通勤', durationText(elapsed + c.total)),
                if (c.cost != null)
                  pair('往返支出', '¥${c.cost!.toStringAsFixed(2)}'),
                t(c.line, 13, color: grey),
              ]),
            if (e.details.isNotEmpty)
              group('行为明细', [
                pair(
                  '摸鱼时长',
                  '${e.raw["minutes"] == null ? "约 " : ""}${e.minutes} 分钟',
                  color: blue,
                ),
                const Divider(),
                for (final detail in e.details)
                  pair(
                    detail['name'],
                    detail['value'],
                    color: detail['fish'] ? blue : grey,
                  ),
                t('评分规则 v${e.snapshot["version"]} · 当日快照', 12, color: grey),
              ]),
          ],
        ),
      ),
    );
  }
}

Widget weekStrip(
  Map<String, dynamic> records,
  String day,
  VoidCallback more,
  BuildContext context,
) {
  final base = DateTime.parse(day);
  final dates = List.generate(
    7,
    (i) => DateTime(base.year, base.month, base.day - 6 + i),
  );
  return Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(Layout.radius),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 15),
      child: Column(
        children: [
          Row(
            children: [
              t('近七天心情', 16),
              const Spacer(),
              TextButton(onPressed: more, child: const Text('全部记录 ›')),
            ],
          ),
          Row(
            children: [
              for (final d in dates)
                Expanded(
                  child: Builder(
                    builder: (_) {
                      final e = JournalEntry(_id(d), records[_id(d)] ?? {});
                      return InkWell(
                        onTap: e.hasData
                            ? () => openEntry(context, e, records)
                            : more,
                        child: Column(
                          children: [
                            t('周${"一二三四五六日"[d.weekday - 1]}', 11, color: grey),
                            const SizedBox(height: 6),
                            Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: box(d == base ? mint : paper),
                              child: e.mood.isNotEmpty
                                  ? t(e.mood.split(' ').first, 21)
                                  : Icon(
                                      e.hasData
                                          ? Icons.bookmark_rounded
                                          : Icons.remove_rounded,
                                      size: 16,
                                      color: grey,
                                    ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
