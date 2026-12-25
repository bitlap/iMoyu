part of 'main.dart';

String _span(int minutes) =>
    minutes < 60 ? '$minutes分钟' : durationText(minutes);

extension _WorkDay on JournalEntry {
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

/// Generated on demand. Never attach these strings to a snapshot or a poster.
class DayReview {
  final JournalEntry entry;
  final Map<String, dynamic> records;
  final double hourly;
  DayReview(this.entry, {this.records = const {}, this.hourly = 0});

  late final _names = entry.ids.map((i) => items[i].$2).toSet();
  late final _previous = () {
    final d = DateTime.parse(entry.day);
    return [
          for (var i = 1; i <= 7; i++)
            _id(DateTime(d.year, d.month, d.day - i)),
        ]
        .where(records.containsKey)
        .map((key) => JournalEntry(key, records[key]))
        .where((e) => e.hasData)
        .toList();
  }();

  bool get timingConflict {
    final r = entry.schedule;
    return _names.contains('准点下班') &&
        r != null &&
        entry.shift != null &&
        entry.end!.difference(r.at(entry.start!, r.finish)).inMinutes >= 10;
  }

  String? get betweenShifts {
    final start = entry.start;
    final previous = _previous.firstOrNull;
    if (start == null || previous == null || previous.shift == null) {
      return null;
    }
    final gap = start.difference(previous.end!).inMinutes;
    if (gap <= 0 || gap > 1440) return null;
    final lead = '上次下班到这次上班相隔${_span(gap)}';
    final back = previous.trip, go = entry.trip;
    if (back == null || go == null) return '$lead。';
    final travel = back.back + go.go;
    if (travel <= 0 || gap <= travel) return '$lead。';
    return '$lead，扣掉上次回程和这次去程，还剩约${_span(gap - travel)}。';
  }

  String get headline {
    final e = entry, p = e.pressure, has = _names.contains;
    if (timingConflict) return '你记了「准点下班」，下班卡却打得晚。是忘了打卡吗？可以回头核对一下。';
    final tired = e.mood == feelings[3] || e.mood == feelings[4];
    final source = p.names[p.top].firstOrNull ?? Pressure.labels[p.top];
    if (tired &&
        (p.score ?? 0) >= 50 &&
        (e.sky == skies[3] || e.sky == skies[4])) {
      return '雨点在加班，你还得应付「$source」。累了就让自己歇一会儿。';
    }
    if (has('边吃边干') && e.worked != null && e.shift! > e.worked!) {
      return '午休排在日程里，工作却跟着进了饭盒。净工时仍按排班扣除午休。';
    }
    if (has('连环开会') && has('反复改稿')) return '会上说再改一版，文件夹里已经能办一场版本展了。';
    if (has('连环开会') && has('开会走神')) return '人参加了每一场会，思绪倒是准点下班了。';
    if (has('临时救火') && has('需求又变了')) return '火刚扑灭，需求又递来了一盒火柴。';
    if (has('边吃边干') && has('回消息轰炸')) return '一口饭配三条消息，下顿让筷子独占双手吧。';
    if (has('被迫加班') && has('下班接电话')) return '打卡机放你走了，电话又把工位搬进了口袋。';
    if (has('老板画饼') && has('研究午饭')) return '老板的饼填不饱肚子，午饭菜单还得自己研究。';
    if (has('达成目标') && has('收到表扬')) return '目标打了勾，表扬也到账。这条值得截个图。';
    if (has('临时救火') && has('准点下班')) return '既灭了火，又保住了下班时间。今天的救援名单里有自己。';
    if (has('电量告急') && has('咖啡放风')) return '咖啡来接班了，你也该有个自己的休息位。';
    if ((p.score ?? 0) >= 50 && tired) {
      return '光是「$source」就够忙了，累了也不用给自己写检讨。';
    }
    if (p.positives.isNotEmpty && (p.score ?? 0) > 0) {
      return '忙着$source，也有「${p.positives.first}」这件好事，值得单独记一笔。';
    }
    if (e.worked != null && e.worked! >= e.schedule!.net + 60) {
      return '净工时比排班多了${_span(e.worked! - e.schedule!.net)}，今天的工位有点黏人。';
    }
    if ((e.trip?.total ?? 0) >= 100 && tired) {
      return '光是来回就要${_span(e.trip!.total)}，坐到工位前已经跑完了上半场。';
    }
    if (p.positives.isNotEmpty) return '「${p.positives.first}」值得高亮，今天的好消息不用折叠。';
    final joke = jokeFor(e.ids);
    if (joke.isNotEmpty) return joke;
    if ((p.score ?? 0) > 0) return '「$source」是这天的压力来源之一。${p.advice}';
    if (has('刷短视频') && has('群聊吃瓜')) return '短视频负责播报，群聊负责评论，工位自带新闻台。';
    if (e.ids.isNotEmpty &&
        e.minutes > 0 &&
        e.shift != null &&
        e.minutes <= e.shift!) {
      final pick = e.ids.where((i) => items[i].$3 > 0).firstOrNull;
      if (pick != null) {
        return '算上「${items[pick].$2}」，今天给自己攒了约${_span(e.minutes)}的空档。';
      }
    }
    if (e.mood.isNotEmpty || (e.sky.isNotEmpty && e.hasData)) {
      return dayLine(e.sky, e.mood, p.score, '');
    }
    if (e.score != null) return rankFor(e.score!).$2;
    if (e.shift != null) return '从上班到下班过了${_span(e.shift!)}，这一天终于可以合上了。';
    if (e.start != null) return '上班卡已打，下班那一格留给收工时的你。';
    return e.trip?.line ?? '今天还没勾选行为，先记一笔吧。';
  }

  String? get comparison {
    final e = entry;
    for (final name in e.pressure.names[e.pressure.top]) {
      final count = _previous
          .where((d) => d.pressure.names.any((a) => a.contains(name)))
          .length;
      if (count >= 2) return '前7天已有$count天记过「$name」，这次又碰上了。';
    }
    String? compare(
      String label,
      int? value,
      int? Function(JournalEntry) read,
      int threshold, {
      bool time = false,
    }) {
      if (value == null) return null;
      final history = _previous.map(read).whereType<int>().toList();
      if (history.length < 3) return null;
      final delta = (value - WeekSummary.mean(history)!).round();
      if (delta.abs() < threshold) return null;
      final amount = time ? _span(delta.abs()) : '${delta.abs()}分';
      return '$label比前7天里${history.length}个有记录日的平均值${time ? (delta > 0 ? '长' : '短') : (delta > 0 ? '高' : '低')}$amount。';
    }

    return compare('压力分', e.pressure.score, (d) => d.pressure.score, 10) ??
        compare('净工时', e.worked, (d) => d.worked, 30, time: true) ??
        compare('摸鱼指数', e.score, (d) => d.score, 10);
  }

  late final details = _details().toList();
  Iterable<String> _details() sync* {
    final e = entry,
        c = e.trip,
        p = e.pressure,
        r = e.schedule,
        work = e.worked;
    final shift = e.shift;
    if (comparison case final String line) yield line;
    if (shift != null) {
      final overnight = _id(e.end!) != _id(e.start!);
      if (work != null && r != null) {
        final lateBy = e.end!.difference(r.at(e.start!, r.finish)).inMinutes;
        final rest = shift - work;
        final finish = lateBy >= 10
            ? '比计划晚打卡${_span(lateBy)}'
            : lateBy <= -10
            ? '比计划早打卡${_span(-lateBy)}'
            : '下班打卡基本准点';
        yield '${overnight ? "跨夜班，" : ""}${rest > 0 ? "按排班扣掉${_span(rest)}午休，" : ""}净工时${_span(work)}，$finish。';
      } else {
        yield '两次打卡相隔${_span(shift)}，没有排班记录，未扣午休。';
      }
    } else if (e.start != null && e.end == null) {
      yield '只记了上班时间，等下班打卡后再算全天工时。';
    }
    if (betweenShifts case final String interval) yield interval;
    if (c != null && !c.remote && c.total > 0) {
      final travel = '${c.estimated ? "约" : ""}${_span(c.total)}';
      if (shift != null) {
        final percent = (100 * c.total / (shift + c.total)).round();
        yield '${c.travelLabel}往返$travel，占在岗和通勤总时间的$percent%。${percent >= 20 ? "这趟路也该领一份全勤奖。" : ""}';
      } else {
        yield '${c.travelLabel}往返$travel。${c.line}';
      }
    } else if (c?.remote == true) {
      yield '居家办公，今天的通勤只剩从床到工位。';
    }
    final fish = e.ids.where((i) => items[i].$3 > 0).toList();
    if (e.minutes > 0 && fish.isNotEmpty) {
      if (work != null && e.minutes > work) {
        yield '摸鱼时长超过了净工时，几件事可能同时发生，记得校准。';
      } else {
        final amount = hourly * e.minutes / 60;
        final cost = c?.remote == false ? c?.cost : null;
        final suffix = hourly > 0 && cost != null && cost > 0 && amount >= cost
            ? '按时薪折算，够付${(amount / cost).floor()}趟这样的往返车费。'
            : work != null && work > 0
            ? '相当于净工时的${(100 * e.minutes / work).toStringAsFixed(1)}%。'
            : hourly > 0
            ? '按时薪折算约能买${(amount / 16).toStringAsFixed(1)}杯16元的奶茶。'
            : '';
        yield '${items[fish.first].$2}${fish.length > 1 ? "等${fish.length}项" : ""}${e.raw["minutes"] == null ? "估计" : "校准后"}共${_span(e.minutes)}。$suffix';
      }
    }
    if (e.mood.isNotEmpty || e.sky.isNotEmpty) {
      final temp = int.tryParse(
        (e.raw['weatherInfo'] ?? '').toString().split('°').first,
      );
      final moodLine = dayLine(e.sky, e.mood, p.score, '');
      if (temp != null && c != null && !c.remote && (temp >= 32 || temp <= 5)) {
        yield '城市气温$temp°C，${c.mode == "自动" ? "" : c.mode}通勤也得过${temp >= 32 ? "高温" : "寒风"}这一关。${dayLine("", e.mood, p.score, "")}';
      } else if (moodLine.isNotEmpty &&
          moodLine != headline &&
          !headline.startsWith('雨点在加班')) {
        yield moodLine;
      }
    }
    final good = p.positives.where((n) => !headline.contains(n)).toList();
    if (good.isNotEmpty) {
      yield '也别漏了好消息，${good.join("、")}。';
    }
  }
}

class _ReviewText extends StatefulWidget {
  final DayReview review;
  const _ReviewText(this.review, {super.key});
  @override
  State<_ReviewText> createState() => _ReviewTextState();
}

class _ReviewTextState extends State<_ReviewText> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) {
    final review = widget.review, lines = review.details;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        t(review.headline, 15),
        for (final line in lines.take(expanded ? lines.length : 1))
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: t(line, 14, w: FontWeight.w500),
          ),
        if (lines.length > 1)
          InkWell(
            onTap: () => setState(() => expanded = !expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  t(
                    expanded ? '收起点评' : '再看${lines.length - 1}条点评',
                    14,
                    color: blue,
                  ),
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    color: blue,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

String? sleepNote(
  SleepPeriod sleep,
  DateTime? start,
  Commute? commute,
  String mood,
  int? pressure,
) {
  final gap = sleep.beforeWork(start);
  if (start != null && gap == null) return null;
  final tired = mood == feelings[3] || mood == feelings[4];
  if (sleep.duration.inMinutes < 360 && (tired || (pressure ?? 0) >= 50)) {
    return '这段睡眠不到6小时，${tired ? "你也记下了${mood.split(" ").last}" : "这天工作压力也不小"}。给自己留点喘气的时间吧。';
  }
  if (gap != null &&
      commute != null &&
      !commute.remote &&
      commute.go > 0 &&
      gap >= commute.go &&
      gap <= 240) {
    final left = gap - commute.go;
    return '扣掉${commute.mode == "自动" ? "" : commute.mode}去程，醒来到打卡之间${left == 0 ? "几乎没留空档" : "约剩${_span(left)}"}。${left <= 15 ? "这节奏，早餐都得掐表。" : ""}';
  }
  if (sleep.duration.inMinutes >= 480 && tired) {
    return '睡了8小时以上，也可以觉得累。今天就照自己的节奏来。';
  }
  return null;
}
