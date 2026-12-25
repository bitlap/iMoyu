part of 'main.dart';

class WeekSummary {
  final DateTime monday;
  final Map<String, dynamic> records;
  WeekSummary(this.records, DateTime date)
    : monday = DateTime(date.year, date.month, date.day - date.weekday + 1);
  DateTime date(int i) => DateTime(monday.year, monday.month, monday.day + i);
  late final entries = List.generate(7, (i) {
    final key = _id(date(i));
    return JournalEntry(key, records[key] ?? {});
  });
  late final logged = entries.where((e) => e.hasData).toList();
  static double? mean(Iterable<int?> values) {
    final a = values.whereType<int>().toList();
    return a.isEmpty ? null : a.reduce((a, b) => a + b) / a.length;
  }

  double? get stress => mean(logged.map((e) => e.pressure.score));
  double? get fish => mean(logged.map((e) => e.score));
  int get minutes => logged.fold(0, (sum, e) => sum + e.minutes);
  late final trips = logged
      .map((e) => e.trip)
      .whereType<Commute>()
      .where((c) => !c.remote)
      .toList();
  int get travel => trips.fold(0, (n, c) => n + c.total);
  late final costs = trips.map((c) => c.cost).whereType<double>().toList();
  double? get expense =>
      costs.isEmpty ? null : costs.fold<double>(0, (n, v) => n + v);
  int? get work {
    final shifts = logged.where((e) => e.start != null && e.end != null);
    if (shifts.isEmpty) return null;
    return shifts.fold<int>(0, (n, e) {
      final rest = e.raw['plan'] == null
          ? 0
          : Routine.read(e.raw['plan']).rest(e.start!, e.end!);
      return n + e.end!.difference(e.start!).inMinutes - rest;
    });
  }

  String? get reflection {
    final highlights = <String>[];
    final top = causes.firstOrNull;
    final factor = factors[top?.key];
    if (top != null && top.value >= 2 && factor != null && factor.$1 >= 0) {
      highlights.add(
        '这周有${top.value}天记了「${top.key}」。${Pressure.tips[factor.$1]}',
      );
    }
    final longer = logged
        .where((e) => e.worked != null && e.worked! > e.schedule!.net)
        .toList();
    final extra = longer.fold<int>(
      0,
      (n, e) => n + e.worked! - e.schedule!.net,
    );
    if (extra >= 30) {
      highlights.add('有${longer.length}天净工时超过排班，这几天合计多了${_span(extra)}。');
    }
    final good = logged.where((e) => e.pressure.positives.isNotEmpty).length;
    if (good > 0) highlights.add('还有$good天记下了好事，翻回去看看吧。');
    if (highlights.isEmpty && trips.length >= 2) {
      highlights.add(
        '通勤日平均往返${trips.any((c) => c.estimated) ? "约" : ""}${_span((travel / trips.length).round())}，路上也占了一段自己的时间。',
      );
    }
    return highlights.isEmpty ? null : highlights.join();
  }

  List<MapEntry<String, int>> get causes {
    final count = <String, int>{};
    for (final e in logged) {
      for (final n in e.pressure.names.expand((a) => a).toSet()) {
        count[n] = (count[n] ?? 0) + 1;
      }
    }
    return count.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }
}

class WeeklyPage extends StatefulWidget {
  final Map<String, dynamic> records;
  final double rate;
  const WeeklyPage(this.records, this.rate, {super.key});
  @override
  State<WeeklyPage> createState() => _WeeklyState();
}

class _WeeklyState extends State<WeeklyPage> {
  int offset = 0;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final w = WeekSummary(
      widget.records,
      DateTime(now.year, now.month, now.day - offset * 7),
    );
    final last = WeekSummary(widget.records, w.date(-7));
    String md(DateTime d) => '${d.month}月${d.day}日';
    String value(double? v) => v?.toStringAsFixed(1) ?? '—';
    Widget stat(String name, String n) => Expanded(
      child: Column(
        children: [
          FittedBox(child: t(n, 23, w: FontWeight.w800)),
          t(name, 12, color: grey),
        ],
      ),
    );
    Widget group(String title, List<Widget> lines) => Container(
      margin: const EdgeInsets.only(top: 12),
      decoration: box(Colors.white),
      padding: Layout.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          t(title, 17, w: FontWeight.w700),
          const SizedBox(height: 12),
          ...lines,
        ],
      ),
    );
    Widget pair(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: t(k, 14, color: grey)),
          t(v, 15),
        ],
      ),
    );
    final delta = w.stress == null || last.stress == null
        ? null
        : w.stress! - last.stress!;
    return Scaffold(
      appBar: AppBar(
        title: const Text('打工周报'),
        actions: [
          TextButton(
            onPressed: () => setState(() => offset = 0),
            child: const Text('本周'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: Layout.page,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: '上一周',
                  onPressed: () => setState(() => offset++),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Center(
                    child: t(
                      '${w.monday.year}年  ${md(w.monday)} – ${md(w.date(6))}',
                      15,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '下一周',
                  onPressed: offset == 0
                      ? null
                      : () => setState(() => offset--),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            Sea(
              child: Padding(
                padding: Layout.inset,
                child: Column(
                  children: [
                    Row(
                      children: [
                        stat('记录天数', '${w.logged.length} 天'),
                        stat('平均摸鱼分', value(w.fish)),
                        stat('平均压力分', value(w.stress)),
                      ],
                    ),
                    const Divider(height: 28),
                    Row(
                      children: [
                        Expanded(
                          child: t(
                            w.logged.isEmpty
                                ? '这周还没有日记'
                                : '摸鱼 ${durationText(w.minutes)}',
                            15,
                          ),
                        ),
                        t(
                          w.work == null
                              ? '工时待补'
                              : '净工时 ${durationText(w.work!)}',
                          14,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (w.reflection case final String line)
              group('这周的小发现', [t(line, 15)]),
            group('压力趋势', [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (i, e) in w.entries.indexed)
                    Expanded(
                      child: InkWell(
                        onTap: e.hasData
                            ? () => openEntry(context, e, widget.records)
                            : null,
                        child: Column(
                          children: [
                            t(
                              e.pressure.score?.toString() ?? '—',
                              12,
                              color: grey,
                            ),
                            const SizedBox(height: 6),
                            Container(
                              height: 4 + (e.pressure.score ?? 0) * .88,
                              width: 18,
                              decoration: box(
                                e.pressure.score == null
                                    ? track
                                    : e.pressure.score! >= 50
                                    ? pressureColors[0]
                                    : blue,
                                8,
                              ),
                            ),
                            const SizedBox(height: 8),
                            t('一二三四五六日'[i], 13),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const Divider(height: 24),
              t(
                delta == null
                    ? '上周或本周暂无可比较的压力分'
                    : '较上周均分${delta.abs() < .05
                          ? "持平"
                          : delta > 0
                          ? "上升 ${value(delta)} 分"
                          : "下降 ${value(-delta)} 分"}',
                14,
                color: blue,
              ),
              const SizedBox(height: 6),
              t('仅统计有评分的日期。点星期看日记，横线表示未评估。', 12, color: grey),
              for (final cause in w.causes.take(3))
                pair(cause.key, '${cause.value} 天'),
            ]),
            group('通勤成本', [
              pair('通勤天数', '${w.trips.length} 天'),
              pair(
                '往返总用时',
                w.trips.isEmpty
                    ? "—"
                    : "${w.trips.any((c) => c.estimated) ? "约" : ""}${durationText(w.travel)}",
              ),
              if (w.expense != null)
                pair(
                  '历史交通支出 · 已记 ${w.costs.length} 天',
                  w.expense == null
                      ? '未填写'
                      : '¥${w.expense!.toStringAsFixed(2)}',
                ),
              pair(
                '时间折算',
                widget.rate <= 0
                    ? '请先填工资条'
                    : w.trips.isEmpty
                    ? '—'
                    : '¥${(widget.rate * w.travel / 60).toStringAsFixed(2)}',
              ),
              const SizedBox(height: 6),
              t('地图估时按本次工资条折算，不代表实际车费。居家办公不计通勤。', 12, color: grey),
            ]),
            group('每日回顾', [
              if (w.logged.isEmpty) t('记录后，这里会显示每天的详情。', 14, color: grey),
              for (final e in w.logged.reversed)
                tileRow(
                  Icons.today_rounded,
                  '${e.day.substring(5)}  ${e.mood}',
                  '摸鱼 ${e.score ?? "—"}   ·   压力 ${e.pressure.score ?? "—"}',
                  () => openEntry(context, e, widget.records),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}
