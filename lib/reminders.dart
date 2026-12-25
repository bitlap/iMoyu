part of 'routine.dart';

class Reminders {
  final bool arrival, departure;
  final int beforeStart, beforeEnd;
  final Set<int> days;
  const Reminders({
    this.arrival = false,
    this.departure = false,
    this.beforeStart = 10,
    this.beforeEnd = 5,
    this.days = const {1, 2, 3, 4, 5},
  });
  bool get enabled => arrival || departure;
  factory Reminders.read(Map? raw) {
    final days = (raw?['days'] as List?)
        ?.whereType<int>()
        .where((d) => d >= 1 && d <= 7)
        .toSet();
    int lead(String key, int fallback) =>
        raw?[key] is int ? (raw![key] as int).clamp(0, 180) : fallback;
    return Reminders(
      arrival: raw?['arrival'] == true,
      departure: raw?['departure'] == true,
      beforeStart: lead('beforeStart', 10),
      beforeEnd: lead('beforeEnd', 5),
      days: days == null || days.isEmpty ? const {1, 2, 3, 4, 5} : days,
    );
  }
  Map<String, dynamic> get data => {
    'arrival': arrival,
    'departure': departure,
    'beforeStart': beforeStart,
    'beforeEnd': beforeEnd,
    'days': days.toList()..sort(),
  };
  Reminders change({bool? first, bool? on, int? lead, Set<int>? repeat}) =>
      Reminders(
        arrival: first == true ? on ?? arrival : arrival,
        departure: first == false ? on ?? departure : departure,
        beforeStart: first == true ? lead ?? beforeStart : beforeStart,
        beforeEnd: first == false ? lead ?? beforeEnd : beforeEnd,
        days: repeat ?? days,
      );
  int minute(Routine r, bool first) =>
      first ? r.begin - beforeStart : r.begin + r.offset(r.finish) - beforeEnd;
  String preview(Routine r, bool first) {
    final m = minute(r, first);
    return '${m < 0
        ? "前一天 "
        : m >= 1440
        ? "次日 "
        : ""}${clockText(m)}';
  }

  String summary(Routine r) => !enabled
      ? '未开启 · 可分别设置提前时间'
      : [
          if (arrival) '上班 ${preview(r, true)}',
          if (departure) '下班 ${preview(r, false)}',
        ].join('  ·  ');
  // Days are shift-start ISO weekdays. iOS uses Sunday = 1.
  List<Map<String, Object>> requests(Routine r) {
    final rows = <Map<String, Object>>[];
    for (final first in [true, false]) {
      if (!(first ? arrival : departure)) continue;
      final m = minute(r, first);
      final delta = m < 0
          ? -1
          : m >= 1440
          ? 1
          : 0;
      for (final d in days.toList()..sort()) {
        rows.add({
          'id': '${first ? "in" : "out"}.$d',
          'weekday': (d + delta) % 7 + 1,
          'hour': (m % 1440) ~/ 60,
          'minute': m % 60,
          'title': first ? '上班打卡提醒' : '下班打卡提醒',
          'body':
              '${clockText(first ? r.begin : r.finish)} ${first ? "上班" : "下班"}，长按通知可打卡。已打卡可忽略。',
        });
      }
    }
    return rows;
  }
}

// Serialize reconciliation so a previous refresh cannot restore an old schedule.
class ReminderSync {
  static Future<void> _tail = Future.value();
  static Future<String> apply(Routine r) {
    final task = _tail.then((_) async {
      try {
        return await routineChannel.invokeMethod<String>(
              'scheduleReminders',
              r.reminders.requests(r),
            ) ??
            'error';
      } catch (_) {
        return 'error';
      }
    });
    _tail = task.then((_) {});
    return task;
  }
}

class ReminderPanel extends StatefulWidget {
  final Routine routine;
  final ValueChanged<Reminders> onChanged;
  const ReminderPanel(this.routine, this.onChanged, {super.key});
  @override
  State<ReminderPanel> createState() => _ReminderPanelState();
}

class _ReminderPanelState extends State<ReminderPanel> {
  Reminders get config => widget.routine.reminders;
  bool pending = false;
  String? status;
  late final AppLifecycleListener listener;
  @override
  void initState() {
    super.initState();
    listener = AppLifecycleListener(onResume: check);
    check();
  }

  @override
  void dispose() {
    listener.dispose();
    super.dispose();
  }

  Future<void> check() async {
    if (pending) return;
    try {
      final value = await routineChannel.invokeMethod<String>(
        'notificationStatus',
      );
      if (mounted && !pending) setState(() => status = value);
    } catch (_) {}
  }

  Future<void> toggle(bool first, bool on) async {
    if (pending) return;
    if (on) {
      setState(() => pending = true);
      String? result;
      try {
        result = await routineChannel.invokeMethod<String>(
          'authorizeNotifications',
        );
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        pending = false;
        status = result ?? 'error';
      });
      if (result != 'allowed') return;
    }
    widget.onChanged(config.change(first: first, on: on));
  }

  Future<void> pick(bool first) async {
    final initial = first ? config.beforeStart : config.beforeEnd;
    final field = TextEditingController(text: '$initial');
    String? error;
    ModalRoute<dynamic>? sheet;
    final value = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        sheet = ModalRoute.of(ctx);
        return StatefulBuilder(
          builder: (ctx, update) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              32 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                t(first ? '上班前多久提醒？' : '下班前多久提醒？', 20, w: FontWeight.w700),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final n in [0, 5, 10, 15, 30, 60])
                      ChoiceChip(
                        label: Text(n == 0 ? '准点' : '$n 分钟'),
                        selected: int.tryParse(field.text) == n,
                        selectedColor: mint,
                        showCheckmark: false,
                        onSelected: (_) => update(() {
                          field.text = '$n';
                          error = null;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: field,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  onTap: () => field.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: field.text.length,
                  ),
                  onChanged: (_) => update(() => error = null),
                  decoration: InputDecoration(
                    labelText: '自定义提前时间',
                    suffixText: '分钟',
                    hintText: '0 至 180',
                    errorText: error,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: Layout.action),
                  onPressed: () {
                    final n = int.tryParse(field.text);
                    if (n == null || n > 180) {
                      update(() => error = '请填写 0 至 180 分钟');
                      return;
                    }
                    Navigator.pop(ctx, n);
                  },
                  child: const Text('确定'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (sheet != null) {
      sheet!.completed.whenComplete(field.dispose);
    } else {
      field.dispose();
    }
    if (mounted && value != null) {
      widget.onChanged(config.change(first: first, lead: value));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.routine;
    Widget row(bool first) {
      final on = first ? config.arrival : config.departure;
      final lead = first ? config.beforeStart : config.beforeEnd;
      final color = first ? blue : coral;
      return Column(
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: blue,
            secondary: Container(
              padding: const EdgeInsets.all(9),
              decoration: box(color.withValues(alpha: .1), 12),
              child: Icon(
                first ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined,
                color: color,
                size: 21,
              ),
            ),
            title: t(first ? '上班提醒' : '下班提醒', 16),
            subtitle: t(
              '${!first && r.finish < r.begin ? "次日 " : ""}${clockText(first ? r.begin : r.finish)} ${first ? "上班" : "下班"}',
              13,
              color: grey,
            ),
            value: on,
            onChanged: pending ? null : (v) => toggle(first, v),
          ),
          if (on)
            Material(
              color: mint,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => pick(first),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: t(
                          lead == 0 ? '准点提醒' : '提前 $lead 分钟',
                          15,
                          color: blue,
                        ),
                      ),
                      t(
                        config.preview(r, first),
                        16,
                        color: blue,
                        w: FontWeight.w700,
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: blue,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (on) const SizedBox(height: 12),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(Layout.radius),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: [row(true), const Divider(height: 1), row(false)],
            ),
          ),
        ),
        if (status == 'denied')
          TextButton.icon(
            onPressed: () async {
              await routineChannel.invokeMethod<bool>('notificationSettings');
            },
            icon: const Icon(Icons.notifications_off_outlined),
            label: const Text('通知已关闭，前往系统设置开启'),
          ),
        if (status == 'error') t('暂时无法申请通知权限，请稍后重试。', 13, color: danger),
        if (config.enabled) ...[
          heading('重复日期'),
          Container(
            decoration: box(Colors.white),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Row(
              children: [
                for (int i = 1; i <= 7; i++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: config.days.contains(i),
                      label: '周${"一二三四五六日"[i - 1]}',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          final days = {...config.days};
                          if (!days.add(i)) days.remove(i);
                          if (days.isEmpty) {
                            ScaffoldMessenger.of(context)
                              ..clearSnackBars()
                              ..showSnackBar(
                                const SnackBar(content: Text('请至少选择一天')),
                              );
                            return;
                          }
                          widget.onChanged(config.change(repeat: days));
                        },
                        child: SizedBox(
                          height: 44,
                          child: Center(
                            child: AnimatedContainer(
                              duration: Motion.timing(context),
                              curve: Motion.curve,
                              width: 36,
                              height: 36,
                              alignment: Alignment.center,
                              decoration: box(
                                config.days.contains(i) ? blue : paper,
                                18,
                              ),
                              child: t(
                                '一二三四五六日'[i - 1],
                                15,
                                color: config.days.contains(i)
                                    ? Colors.white
                                    : grey,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        t('按上班当天选星期，跨夜班自动换算。保存后按周重复，不自动跳过节假日或已打卡的班次。', 13, color: grey),
        const SizedBox(height: 16),
      ],
    );
  }
}
