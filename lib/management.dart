part of 'main.dart';

List<int> frequent(Map<String, dynamic> records, String day) {
  final counts = <int, int>{};
  final today = DateTime.parse(day);
  for (final entry in records.entries) {
    final d = today.difference(DateTime.parse(entry.key)).inDays;
    if (d <= 0 || d > 30) continue;
    for (final i in decodeActivities(entry.value)) {
      counts[i] = (counts[i] ?? 0) + 1;
    }
  }
  final ranked = counts.keys.toList()
    ..sort(
      (a, b) => counts[a] == counts[b]
          ? a.compareTo(b)
          : counts[b]!.compareTo(counts[a]!),
    );
  return ranked.take(6).toList();
}

extension _More on _Home {
  void weekly() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => WeeklyPage(records, rate)),
  );
  void shortcuts() => showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          t('快捷打卡', 21, w: FontWeight.w800),
          heading('打卡提醒'),
          t('长按提醒，选择「上班打卡」或「下班打卡」。解锁后自动记录当前时间，普通轻点通知只会打开应用。', 15),
          heading('锁屏小组件 · iOS 17 起'),
          t('长按锁定屏幕，选择「自定」和「锁定屏幕」，在时钟下添加「摸鱼鱼打卡」。点上班或下班，解锁后打开应用记录。', 15),
          heading('快捷指令 · iOS 16 起'),
          t('在「快捷指令」搜索摸鱼鱼，选择「上班打卡」或「下班打卡」。也可以对 Siri 说「用摸鱼鱼上班打卡」。', 15),
          const SizedBox(height: 16),
          t('重复点击同一动作不会覆盖已有时间。打卡后可在首页撤销。', 13, color: grey),
        ],
      ),
    ),
  );
  Future<void> manage() async {
    if (!ready || managing) return;
    managing = true;
    try {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DataPage(records, (next) async {
            await store.write(next);
            if (!mounted) return;
            records = next;
            refreshDay(restore: true);
          }),
        ),
      );
    } finally {
      managing = false;
      if (mounted) consumePunch();
    }
  }
}

class DataPage extends StatefulWidget {
  final Map<String, dynamic> records;
  final Future<void> Function(Map<String, dynamic>) save;
  const DataPage(this.records, this.save, {super.key});
  @override
  State<DataPage> createState() => _DataPageState();
}

class _DataPageState extends State<DataPage> {
  late Map<String, dynamic> rows = Map.of(widget.records);
  bool waiting = false;
  Future<void> act(String? day, {bool export = false}) async {
    if (waiting) return;
    final title = export
        ? '导出日记？'
        : day == null
        ? '清空全部日记？'
        : '删除 $day 的日记？';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(
          export
              ? 'JSON 文件包含城市、心情、打卡、通勤支出和评分明细。请只保存到可信位置。'
              : '操作不可撤销。作息、常用地址和通知设置会保留。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: t(
              export ? '继续导出' : '确认删除',
              15,
              color: export ? blue : danger,
            ),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    setState(() => waiting = true);
    try {
      if (export) {
        await routineChannel.invokeMethod<bool>(
          'exportDiary',
          jsonEncode({'format': 'moyuyu-1', 'days': rows}),
        );
      } else {
        final next = Map.of(rows);
        if (day == null) {
          next.clear();
        } else {
          next.remove(day);
        }
        await widget.save(next);
        if (mounted) setState(() => rows = next);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('操作失败，请稍后再试')));
      }
    } finally {
      if (mounted) setState(() => waiting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final keys =
        rows.keys.where((key) => JournalEntry(key, rows[key]).hasData).toList()
          ..sort((a, b) => b.compareTo(a));
    return PopScope(
      canPop: !waiting,
      child: Scaffold(
        appBar: AppBar(title: const Text('数据管理')),
        body: SafeArea(
          child: ListView.builder(
            padding: Layout.page,
            itemCount: keys.length + 1,
            itemBuilder: (ctx, i) {
              if (i == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Sea(
                      child: Padding(
                        padding: Layout.inset,
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  t('本机日记 · ${keys.length} 天', 20),
                                  const SizedBox(height: 8),
                                  t('已按日保存评分快照', 13),
                                ],
                              ),
                            ),
                            const CustomPaint(
                              size: Size(90, 75),
                              painter: Fish(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (waiting) const LinearProgressIndicator(),
                    if (rows.isNotEmpty)
                      groupCard([
                        tileRow(
                          Icons.ios_share_rounded,
                          '导出日记',
                          'JSON 文件，不含常用地址和月薪',
                          () => act(null, export: true),
                        ),
                        tileRow(
                          Icons.delete_outline_rounded,
                          '清空全部日记',
                          '保留作息与提醒',
                          () => act(null),
                          color: danger,
                        ),
                      ]),
                    heading(keys.isEmpty ? '暂无记录' : '按日管理'),
                  ],
                );
              }
              final key = keys[i - 1];
              final e = JournalEntry(key, rows[key]);
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: t('$key  ${e.mood}', 15),
                subtitle: t(
                  '摸鱼 ${e.score ?? "—"}  ·  压力 ${e.pressure.score ?? "—"}',
                  13,
                  color: grey,
                ),
                onTap: () => openEntry(context, e, rows),
                trailing: IconButton(
                  tooltip: '删除 $key',
                  onPressed: waiting ? null : () => act(key),
                  icon: const Icon(Icons.delete_outline_rounded, color: danger),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
