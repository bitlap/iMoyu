part of 'main.dart';

extension _Checkin on _Home {
  void quickFill() {
    final (a, b) = plan.fill(DateTime.parse(day), DateTime.now(), start, end);
    if (a == start && b == end) return;
    final old = start, oldEnd = end, original = day, oldPlan = pinned;
    change(() {
      start = a;
      end = b;
      pinned ??= routine;
    });
    persist();
    confirmation('已按作息补卡', original, old, oldEnd, oldPlan);
  }

  void confirmation(
    String message,
    String original,
    DateTime? old,
    DateTime? oldEnd,
    Routine? oldPlan,
  ) {
    final a = start, b = end;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          content: Text(message),
          action: SnackBarAction(
            label: '撤销',
            onPressed: () {
              if (!mounted || day != original || a != start || b != end) return;
              change(() {
                start = old;
                end = oldEnd;
                pinned = oldPlan;
              });
              persist();
            },
          ),
        ),
      );
  }

  void punch() {
    final current = DateTime.now();
    final previous = day, old = start, oldEnd = end, oldPlan = pinned;
    final now = DateTime(
      current.year,
      current.month,
      current.day,
      current.hour,
      current.minute,
    );
    change(() {
      if (end != null && keyOf(now) != day) {
        day = keyOf(now);
        chosen.clear();
        actual = null;
        start = null;
        end = null;
        customTrip = false;
        resetRoute();
        dailyTrip = null;
        city = '';
        pinned = null;
        sky = mood = weatherInfo = '';
      }
      if (start == null) {
        start = now;
        pinned = routine;
      } else {
        end ??= now;
      }
    });
    persist();
    syncWeather();
    confirmation(
      '${end == null ? "上班" : "下班"}已记录 · ${hm(now)}',
      day,
      previous == day ? old : null,
      previous == day ? oldEnd : null,
      previous == day ? oldPlan : null,
    );
  }

  Future<void> settings() async {
    var from = start, to = end;
    String? warning;
    final originalDay = day;
    final base = DateTime.parse(day);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          Future<void> pick(bool first) async {
            final picked = await showTimePicker(
              context: ctx,
              initialTime: TimeOfDay.fromDateTime(
                (first ? from : to) ?? DateTime.now(),
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(alwaysUse24HourFormat: true),
                child: child!,
              ),
            );
            if (picked == null || !ctx.mounted) return;
            final value = DateTime(
              base.year,
              base.month,
              base.day,
              picked.hour,
              picked.minute,
            );
            update(() {
              warning = null;
              if (first) {
                from = value;
              } else {
                to = value;
              }
            });
          }

          final history =
              records.keys
                  .where((k) => k != day && JournalEntry(k, records[k]).hasData)
                  .toList()
                ..sort((a, b) => b.compareTo(a));
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              22,
              4,
              22,
              32 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                t('本次打卡', 23, w: FontWeight.w900),
                const SizedBox(height: 6),
                t('$originalDay  ·  可补打卡或修改时间', 14, color: grey),
                const SizedBox(height: 16),
                t(
                  city.isEmpty
                      ? '城市与天气由系统定位自动获取，未授权也能打卡。'
                      : '📍 $city  ·  城市与天气自动记录',
                  13,
                  color: grey,
                ),
                const SizedBox(height: Layout.gap),
                Row(
                  children: [
                    for (final first in [true, false])
                      Expanded(
                        child: TextButton(
                          onPressed: () => pick(first),
                          child: t(
                            '${first ? "上班" : "下班"}  ${hm(first ? from : to)}',
                            17,
                            color: blue,
                          ),
                        ),
                      ),
                  ],
                ),
                t('下班早于上班按次日计算。净工时只扣除与打卡区间重叠的午休。', 13, color: grey),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => update(() {
                        from = to = null;
                        warning = null;
                      }),
                      child: const Text('清空时间'),
                    ),
                    if (to != null)
                      TextButton(
                        onPressed: () => update(() => to = null),
                        child: const Text('撤销下班'),
                      ),
                  ],
                ),
                if (warning != null) t(warning!, 14, color: danger),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: blue,
                    minimumSize: Layout.action,
                  ),
                  onPressed: () {
                    if (from == null && to != null) {
                      update(() => warning = '请先补上班时间');
                      return;
                    }
                    if (from != null && to != null) {
                      final v = DateTime(
                        base.year,
                        base.month,
                        base.day,
                        to!.hour,
                        to!.minute,
                        to!.second,
                        to!.millisecond,
                        to!.microsecond,
                      );
                      to = v.isBefore(from!)
                          ? v.add(const Duration(days: 1))
                          : v;
                    }
                    final now = DateTime.now();
                    if (from?.isAfter(now) == true ||
                        to?.isAfter(now) == true) {
                      update(() => warning = '打卡时间不能晚于现在，请检查上下班时间');
                      return;
                    }
                    Navigator.pop(ctx, true);
                  },
                  child: t('保存打卡', 16, color: Colors.white),
                ),
                if (history.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  t('最近记录', 17),
                  for (final k in history.take(5))
                    ListTile(
                      onTap: () =>
                          openEntry(ctx, JournalEntry(k, records[k]), records),
                      contentPadding: EdgeInsets.zero,
                      title: Text('$k  ${records[k]["city"]}'),
                      subtitle: Text(
                        [
                          records[k]["sky"],
                          records[k]["mood"],
                        ].whereType<String>().join("  "),
                      ),
                      trailing: Text(
                        '${hm(DateTime.tryParse(records[k]["start"]))} — ${hm(DateTime.tryParse(records[k]["end"] ?? ""))}',
                      ),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
    if (saved == true && mounted && originalDay == day) {
      change(() {
        pinned = from == null ? null : plan;
        start = from;
        end = to;
      });
      persist();
    }
  }

  Widget clockCard() {
    final next = end != null && day != keyOf(DateTime.now());
    final (a, b) = plan.fill(DateTime.parse(day), DateTime.now(), start, end);
    final fill = ready && (a != start || b != end);
    final prompt = start == null && b != null
        ? '补全天'
        : start == null
        ? '补上班'
        : '补下班';
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(Layout.radius),
      child: InkWell(
        onTap: settings,
        borderRadius: BorderRadius.circular(Layout.radius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (day != keyOf(DateTime.now()))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: t('跨日班次 · $day', 13, color: grey),
                ),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, color: blue, size: 20),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      city.isNotEmpty
                          ? city
                          : weatherBusy
                          ? '定位中…'
                          : '本次打卡',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        color: ink,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const Icon(Icons.edit_outlined, size: 16, color: grey),
                  const SizedBox(width: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: blue),
                    onPressed: !ready
                        ? null
                        : end == null || next
                        ? punch
                        : settings,
                    child: t(
                      next
                          ? '今日上班'
                          : start == null
                          ? '上班打卡'
                          : end == null
                          ? '下班打卡'
                          : '修改打卡',
                      14,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  t('上班 ${hm(start)}', 14),
                  const Spacer(),
                  t(
                    '下班 ${end != null && keyOf(end!) != day ? "次日 " : ""}${hm(end)}',
                    14,
                  ),
                  const Spacer(),
                  t(
                    start == null
                        ? '待打卡'
                        : end == null
                        ? '在岗中'
                        : '已下班',
                    13,
                    color: blue,
                  ),
                ],
              ),
              if (end == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: t(
                            '作息  ${clockText(plan.begin)} – ${plan.finish < plan.begin ? "次日 " : ""}${clockText(plan.finish)}',
                            13,
                            color: grey,
                          ),
                        ),
                      ),
                      if (fill)
                        InkWell(
                          onTap: quickFill,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            decoration: box(mint, 12),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            child: t('按作息$prompt', 13, color: blue),
                          ),
                        )
                      else
                        TextButton(
                          onPressed: configure,
                          child: const Text('设置作息'),
                        ),
                    ],
                  ),
                ),
              const Divider(height: 12),
              if (trip != null ||
                  (routine.autoRoute && (end == null || pendingRoute))) ...[
                tripBar(),
                const Divider(height: 6),
              ],
              Row(
                children: [
                  Expanded(
                    child: weatherBlocked
                        ? TextButton.icon(
                            onPressed: openLocationSettings,
                            icon: const Icon(
                              Icons.location_off_outlined,
                              size: 17,
                            ),
                            label: const Text(
                              '开启定位',
                              style: TextStyle(fontSize: 14),
                            ),
                          )
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: t(
                              sky.isNotEmpty
                                  ? '$sky ${weatherInfo.split(" · ").first}'
                                  : weatherBusy
                                  ? '正在获取天气…'
                                  : '天气暂不可用',
                              15,
                              color: sky.isEmpty ? grey : ink,
                            ),
                          ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: ready ? note : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: t(mood.isEmpty ? '🙂 记心情' : mood, 15),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: grey,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (sleepEnabled)
                _SleepCard(
                  day,
                  start,
                  commute: trip,
                  mood: mood,
                  pressure: Pressure(chosen.map((i) => items[i].$2)).score,
                ),
              if (weatherInfo.isNotEmpty)
                t(
                  'Open-Meteo · ${weatherInfo.split(" · ").last} 城市天气',
                  11,
                  color: grey,
                ),
              if (start != null) ...[
                const Divider(height: 18),
                Wrap(
                  spacing: 8,
                  children: [
                    t('在岗 $span', 12, color: grey),
                    t('午休 $rest 分钟', 12, color: grey),
                    t('净工时 ${durationText(net)}', 12, color: ink),
                    if (elapsed > 0 && report) t(ratio, 12, color: blue),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
