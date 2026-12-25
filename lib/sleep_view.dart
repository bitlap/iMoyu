part of 'main.dart';

extension _SleepSettings on _Home {
  Future<void> configureSleep() async {
    final enable = !sleepEnabled;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      useSafeArea: true,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            t('睡眠与作息', 23, w: FontWeight.w900),
            const SizedBox(height: 16),
            t('按醒来日期展示当天最长的一段睡眠。用睡眠记录的起止时间估算入睡和醒来，实际起床可能更晚。', 15),
            const SizedBox(height: 12),
            t(
              '仅从 Apple 健康读取睡眠，不写入日记、不参与评分，不随图片或文件导出。没有数据时，请在「健康」中检查睡眠记录和读取权限。',
              14,
              color: grey,
            ),
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: enable ? blue : danger,
                minimumSize: Layout.action,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: t(
                enable ? '连接 Apple 健康' : '停止读取睡眠',
                16,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      final active = await routineChannel.invokeMethod<bool>(
        'setSleep',
        enable,
      );
      if (!mounted) return;
      if (active != enable) throw StateError('sleep');
      change(() => sleepEnabled = enable);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('暂时无法更新睡眠设置，请检查设备是否支持 Apple 健康。')),
        );
      }
    }
  }
}

class _SleepCard extends StatefulWidget {
  final String day;
  final DateTime? start;
  final bool history;
  final Commute? commute;
  final int? pressure;
  final String mood;
  const _SleepCard(
    this.day,
    this.start, {
    this.history = false,
    this.commute,
    this.pressure,
    required this.mood,
  });
  @override
  State<_SleepCard> createState() => _SleepCardState();
}

class _SleepCardState extends State<_SleepCard> {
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
  void didUpdateWidget(_SleepCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.day != widget.day || oldWidget.start != widget.start) {
      reading = read();
    }
  }

  Future<SleepPeriod?> read() async {
    final d = DateTime.parse(widget.day);
    final rows = await routineChannel.invokeListMethod<dynamic>('readSleep', [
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
                '${_id(sleep.asleep) == widget.day ? "" : "前一天 "}${clock(sleep.asleep)} 入睡  ·  约 ${clock(sleep.wake)} 醒来',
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
