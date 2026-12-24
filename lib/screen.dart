import 'style.dart';
import 'routine.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

List<(DateTime, DateTime)> workWindows(
  Routine plan,
  DateTime base,
  DateTime? start,
  DateTime? end,
) {
  final first = start ?? plan.at(base, plan.begin);
  final last = end ?? plan.at(base, plan.finish);
  if (!first.isBefore(last)) return [];
  if (!plan.lunch) return [(first, last)];
  final lunch = plan.at(base, plan.pause), resume = plan.at(base, plan.resume);
  return [
    if (first.isBefore(lunch)) (first, last.isBefore(lunch) ? last : lunch),
    if (last.isAfter(resume)) (first.isAfter(resume) ? first : resume, last),
  ];
}

class ScreenPanel extends StatefulWidget {
  final Routine plan;
  final bool wholeDay;
  final String day;
  final DateTime? start, end;
  final VoidCallback manual;
  const ScreenPanel(
    this.plan,
    this.day,
    this.start,
    this.end,
    this.manual, {
    this.wholeDay = false,
    super.key,
  });
  @override
  State<ScreenPanel> createState() => _ScreenPanelState();
}

class _ScreenPanelState extends State<ScreenPanel> {
  bool loading = false;
  String? warning;
  Future<void> open(List<(DateTime, DateTime)> periods) async {
    if (loading) return;
    setState(() {
      loading = true;
      warning = null;
    });
    try {
      final message = await const MethodChannel('moyu/poster')
          .invokeMethod<String>('screen', [
            for (final (a, b) in periods)
              [a.millisecondsSinceEpoch, b.millisecondsSinceEpoch],
          ]);
      if (mounted) setState(() => warning = message);
    } catch (_) {
      if (mounted) setState(() => warning = '暂时无法读取系统报告，可切回手动记录。');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final base = DateTime.parse(widget.day);
    final now = DateTime.now();
    final periods = workWindows(
      widget.plan,
      base,
      widget.start,
      widget.end ?? (widget.start != null ? now : null),
    );
    final available = [
      for (final (a, b) in periods)
        if (a.isBefore(now)) (a, b.isAfter(now) ? now : b),
    ];
    String label(DateTime v) =>
        '${v.day != base.day ? "次日 " : ""}${clockText(v.hour * 60 + v.minute)}';
    return Container(
      padding: Layout.inset,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Layout.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.phone_iphone_rounded, color: blue),
              const SizedBox(width: 6),
              Text(
                widget.wholeDay ? '全天屏幕用量' : '工作时段屏幕用量',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: Layout.gap),
          Text(
            widget.wholeDay
                ? '${widget.day} · 自然日'
                : '${widget.day} · ${widget.start == null
                      ? "计划作息"
                      : widget.end == null
                      ? "上班至今"
                      : "打卡时段"}${widget.plan.lunch ? " · 排除午休" : ""}',
          ),
          const SizedBox(height: 8),
          for (final (a, b) in periods)
            Container(
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              decoration: box(mint, 14),
              child: Row(
                children: [
                  const Icon(Icons.schedule_rounded, color: blue, size: 18),
                  const SizedBox(width: 9),
                  Expanded(
                    child: t('${label(a)} – ${label(b)}', 16, color: blue),
                  ),
                  t(
                    b.isBefore(now)
                        ? '已结束'
                        : a.isBefore(now)
                        ? '进行中'
                        : '未开始',
                    12,
                    color: blue,
                  ),
                ],
              ),
            ),
          const SizedBox(height: Layout.gap),
          const Text(
            '查看应用时长、拿起次数与通知数。系统可能按整点汇总，用量不计入摸鱼分。',
            style: TextStyle(fontSize: 14, height: 1.5, color: grey),
          ),
          const SizedBox(height: Layout.gap),
          FilledButton(
            onPressed: loading || available.isEmpty
                ? null
                : () => open(available),
            style: FilledButton.styleFrom(
              backgroundColor: blue,
              minimumSize: Layout.action,
            ),
            child: Text(
              loading
                  ? '请求中…'
                  : available.isEmpty
                  ? '暂无已过的工作时段'
                  : '授权并查看系统报告',
            ),
          ),
          if (available.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: t('可以切换到全天，或点选之前的日期查看。', 13, color: grey),
            ),
          if (warning != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(warning!, style: const TextStyle(color: warningInk)),
            ),
          if (warning != null)
            TextButton(onPressed: widget.manual, child: const Text('返回手动记录')),
        ],
      ),
    );
  }
}

class UsageHub extends StatefulWidget {
  final String day;
  final Map<String, dynamic> records;
  final Routine plan;
  final DateTime? start, end;
  final VoidCallback manual;
  const UsageHub({
    super.key,
    required this.day,
    required this.records,
    required this.plan,
    required this.start,
    required this.end,
    required this.manual,
  });
  @override
  State<UsageHub> createState() => _UsageState();
}

class _UsageState extends State<UsageHub> {
  int offset = 0;
  bool all = false;
  @override
  Widget build(BuildContext context) {
    final base = DateTime.now();
    final dates = List.generate(
      7,
      (i) => DateTime(base.year, base.month, base.day - 6 + i),
    );
    final date = dates[6 - offset];
    final key = date.toIso8601String().substring(0, 10);
    final row = widget.records[key];
    final routine = row?['plan'] != null
        ? Routine.read(row['plan'])
        : widget.plan;
    final start = key == widget.day
        ? widget.start
        : DateTime.tryParse(row?['start'] ?? '');
    final end = key == widget.day
        ? widget.end
        : DateTime.tryParse(row?['end'] ?? '');
    final finished = key != widget.day && end == null;
    final usePlan = finished || start == null;
    final from = all
        ? date
        : usePlan
        ? null
        : start;
    final to = all
        ? DateTime(date.year, date.month, date.day + 1)
        : usePlan
        ? null
        : end;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(Layout.radius),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 7),
            child: Row(
              children: [
                for (final (i, d) in dates.indexed)
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => offset = 6 - i),
                      borderRadius: BorderRadius.circular(16),
                      child: AnimatedContainer(
                        duration: Motion.timing(context),
                        curve: Motion.curve,
                        decoration: box(
                          i == 6 - offset ? blue : Colors.transparent,
                          17,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Column(
                          children: [
                            t(
                              '周${"一二三四五六日"[d.weekday - 1]}',
                              11,
                              color: i == 6 - offset ? Colors.white : grey,
                            ),
                            const SizedBox(height: 5),
                            t(
                              '${d.day}',
                              18,
                              color: i == 6 - offset ? Colors.white : ink,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Layout.gap),
        ChoiceBar('工作时段', '全天', all, (v) => setState(() => all = v)),
        const SizedBox(height: Layout.gap),
        ScreenPanel(
          all ? const Routine(lunch: false) : routine,
          key,
          from,
          to,
          widget.manual,
          wholeDay: all,
          key: ValueKey((key, all)),
        ),
        const SizedBox(height: Layout.gap),
        groupCard([
          tileRow(
            Icons.fact_check_outlined,
            '对照用量，补记今天',
            '只勾选你认为属于摸鱼的活动',
            widget.manual,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                const Icon(Icons.lock_outline_rounded, color: grey, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: t('系统报告保留在 iOS 扩展内，未授权也能使用手动记录。', 12, color: grey),
                ),
              ],
            ),
          ),
        ]),
      ],
    );
  }
}
