import 'dart:async';

import 'package:imoyu/models/commute.dart';
import 'package:imoyu/models/day_review.dart';
import 'package:imoyu/models/journal_entry.dart';
import 'package:imoyu/models/routine.dart';
import 'package:imoyu/models/sleep.dart';
import 'package:imoyu/services/native_channel.dart';
import 'package:imoyu/widgets/common/style.dart';
import 'package:material_ui/material_ui.dart';

class SleepCard extends StatefulWidget {
  final String day;
  final DateTime? start;
  final bool history;
  final Commute? commute;
  final int? pressure;
  final String mood;
  const SleepCard(
    this.day,
    this.start, {
    super.key,
    this.history = false,
    this.commute,
    this.pressure,
    required this.mood,
  });
  @override
  State<SleepCard> createState() => _SleepCardState();
}

class _SleepCardState extends State<SleepCard> {
  late final AppLifecycleListener listener;
  late Future<SleepPeriod?> reading;
  @override
  void initState() {
    super.initState();
    reading = read();
    listener = AppLifecycleListener(onResume: refresh);
  }

  void refresh() => setState(() => reading = read());
  @override
  void dispose() {
    listener.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(SleepCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.day != widget.day || oldWidget.start != widget.start) {
      reading = read();
    }
  }

  Future<SleepPeriod?> read() async {
    final d = DateTime.parse(widget.day);
    final rows = await nativeChannel.invokeListMethod<dynamic>('readSleep', [
      DateTime(d.year, d.month, d.day - 1).millisecondsSinceEpoch,
      DateTime(d.year, d.month, d.day + 2).millisecondsSinceEpoch,
    ]);
    if (rows == null) return null;
    DateTime date(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);
    return SleepPeriod.mainSleep(d, [
      for (final row in rows) (date(row[0]), date(row[1])),
    ]);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<SleepPeriod?>(
    future: reading,
    builder: (ctx, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const SizedBox.shrink();
      }
      final sleep = snap.data;
      if (widget.history && sleep == null) return const SizedBox.shrink();
      final before = sleep?.beforeWork(widget.start);
      String clock(DateTime dt) => dt.toIso8601String().substring(11, 16);
      return Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: box(mint, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bedtime_outlined, size: 18, color: blue),
                const SizedBox(width: 8),
                Expanded(
                  child: t(
                    sleep == null
                        ? (snap.hasError ? '睡眠读取失败' : '暂无可读取的睡眠')
                        : '睡眠  ${durationText(sleep.duration.inMinutes)}',
                    15,
                    w: FontWeight.w700,
                  ),
                ),
                IconButton(
                  tooltip: '刷新睡眠',
                  onPressed: refresh,
                  icon: const Icon(
                    Icons.refresh_rounded,
                    size: 19,
                    color: blue,
                  ),
                ),
              ],
            ),
            if (sleep != null) ...[
              t(
                '${dayKey(sleep.asleep) == widget.day ? "" : "前一天 "}${clock(sleep.asleep)} 入睡  ·  约 ${clock(sleep.wake)} 醒来',
                14,
              ),
              if (before != null)
                t('醒来到上班打卡  ${durationText(before)}', 13, color: grey),
              if (sleepNote(
                    sleep,
                    widget.start,
                    widget.commute,
                    widget.mood,
                    widget.pressure,
                  )
                  case final String line)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: t(line, 13, color: blue),
                ),
            ] else
              t('请检查「健康」中的睡眠记录和读取权限。', 13, color: grey),
          ],
        ),
      );
    },
  );
}
