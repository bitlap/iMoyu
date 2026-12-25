import 'style.dart';
import 'commute.dart';

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

part 'reminders.dart';

String clockText(int minute) =>
    '${(minute % 1440 ~/ 60).toString().padLeft(2, "0")}:${(minute % 60).toString().padLeft(2, "0")}';
String durationText(int n) => '${n ~/ 60}小时${n % 60 == 0 ? "" : "${n % 60}分"}';

class Routine {
  final String city, home, office;
  final int begin, pause, resume, finish;
  final bool lunch;
  // Legacy defaults never authorize sharing addresses with Maps.
  final Commute? commute;
  final String? routeMode;
  bool get autoRoute =>
      routeMode != null &&
      routeMode != '居家' &&
      home.isNotEmpty &&
      office.isNotEmpty &&
      home != office;
  (String?, String, String, String, int, int) get routeKey =>
      (routeMode, city, home, office, begin, finish);
  int weekdays(DateTime month) {
    final count = DateTime(month.year, month.month + 1, 0).day;
    return [
      for (int i = 1; i <= count; i++)
        if (DateTime(month.year, month.month, i).weekday <= 5) i,
    ].length;
  }

  final Reminders reminders;
  const Routine({
    this.commute,
    this.routeMode,
    this.reminders = const Reminders(),
    this.city = '',
    this.home = '',
    this.office = '',
    this.begin = 540,
    this.pause = 720,
    this.resume = 780,
    this.finish = 1080,
    this.lunch = true,
  });
  factory Routine.read(Map m) => Routine(
    reminders: Reminders.read(m['reminders']),
    commute: Commute.read(m['commute']),
    routeMode: modes.containsKey(m['routeMode']) ? m['routeMode'] : null,
    city: m['city'] ?? '',
    home: m['home'] ?? '',
    office: m['office'] ?? '',
    begin: m['begin'],
    pause: m['pause'],
    resume: m['resume'],
    finish: m['finish'],
    lunch: m['lunch'],
  );
  Map<String, dynamic> get times => {
    'begin': begin,
    'pause': pause,
    'resume': resume,
    'finish': finish,
    'lunch': lunch,
  };
  Map<String, dynamic> get data => {
    ...times,
    'reminders': reminders.data,
    if (commute != null) 'commute': commute?.data,
    if (routeMode != null) 'routeMode': routeMode,
    'city': city,
    'home': home,
    'office': office,
  };
  int offset(int v) => (v - begin) % 1440;
  bool get valid =>
      begin != finish &&
      (!lunch ||
          (offset(pause) > 0 &&
              offset(pause) < offset(resume) &&
              offset(resume) < offset(finish)));
  int get net => offset(finish) - (lunch ? offset(resume) - offset(pause) : 0);
  DateTime at(DateTime base, int v) => DateTime(
    base.year,
    base.month,
    base.day + (v < begin ? 1 : 0),
    v ~/ 60,
    v % 60,
  );
  int rest(DateTime start, DateTime end) {
    if (!lunch || !end.isAfter(start)) return 0;
    final a = at(start, pause), b = at(start, resume);
    return (end.isBefore(b) ? end : b)
        .difference(start.isAfter(a) ? start : a)
        .inMinutes
        .clamp(0, 1440);
  }

  // Fill missing punches only after the corresponding scheduled time.
  (DateTime?, DateTime?) fill(
    DateTime base,
    DateTime now,
    DateTime? from,
    DateTime? to,
  ) {
    final first = at(base, begin), last = at(base, finish);
    final a = from ?? (!first.isAfter(now) ? first : null);
    final b =
        to ??
        (a != null && last.isAfter(a) && !last.isAfter(now) ? last : null);
    return (a, b);
  }
}

const routineChannel = MethodChannel('moyu/poster');

class RoutinePage extends StatefulWidget {
  const RoutinePage(
    this.initial, {
    super.key,
    this.detectedCity = '',
    this.remindersOnly = false,
  });
  final String detectedCity;
  final bool remindersOnly;
  final Routine initial;
  @override
  State<RoutinePage> createState() => _RoutinePageState();
}

class _RoutinePageState extends State<RoutinePage> {
  late final home = TextEditingController(text: widget.initial.home),
      office = TextEditingController(text: widget.initial.office);
  late final times = [
    widget.initial.begin,
    widget.initial.pause,
    widget.initial.resume,
    widget.initial.finish,
  ];
  late bool enabled = widget.initial.routeMode != null;
  late String preference =
      widget.initial.routeMode ?? widget.initial.commute?.mode ?? '自动';
  bool discardLegacy = false;
  bool get needsPlaces => enabled && preference != '居家';
  late Reminders reminders = widget.initial.reminders;
  late bool lunch = widget.initial.lunch;
  bool saving = false, showReminders = false;
  String? error;
  String get routeCity {
    if (widget.remindersOnly) return widget.initial.city;
    if (home.text.trim().isEmpty && office.text.trim().isEmpty) return '';
    final unchanged =
        home.text.trim() == widget.initial.home &&
        office.text.trim() == widget.initial.office;
    if (widget.detectedCity.isEmpty ||
        (unchanged && widget.initial.city.isNotEmpty)) {
      return widget.initial.city;
    }
    return widget.detectedCity;
  }

  Routine get draft => Routine(
    reminders: reminders,
    commute: enabled || discardLegacy ? null : widget.initial.commute,
    routeMode: enabled ? preference : null,
    city: routeCity,
    home: home.text.trim(),
    office: office.text.trim(),
    begin: times[0],
    pause: times[1],
    resume: times[2],
    finish: times[3],
    lunch: lunch,
  );
  @override
  void dispose() {
    home.dispose();
    office.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (saving) return;
    final value = draft;
    if (!widget.remindersOnly && needsPlaces && !value.autoRoute) {
      setState(() => error = '请填写两个不同的地点，或关闭自动通勤');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (await routineChannel.invokeMethod<bool>(
            'storeRoutine',
            jsonEncode(value.data),
          ) !=
          true) {
        throw StateError('save');
      }
      if (mounted) Navigator.pop(context, value);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = '设置保存失败，请重试。';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = draft;
    Widget group(List<Widget> widgets) => Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(Layout.radius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(children: widgets),
      ),
    );
    Widget field(TextEditingController c, String name, IconData icon) =>
        TextField(
          controller: c,
          onChanged: (_) {
            setState(() => error = null);
          },
          enabled: !saving,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: c == home
              ? TextInputAction.next
              : TextInputAction.done,
          decoration: InputDecoration(
            filled: false,
            border: InputBorder.none,
            icon: Icon(icon, color: blue, size: 21),
            labelText: name,
          ),
        );
    Widget timeButton(int i) => Expanded(
      child: InkWell(
        onTap: () async {
          final v = await showTimePicker(
            context: context,
            helpText: ['上班时间', '午休开始', '午休结束', '下班时间'][i],
            initialTime: TimeOfDay(hour: times[i] ~/ 60, minute: times[i] % 60),
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
              child: child!,
            ),
          );
          if (mounted && v != null) {
            setState(() => times[i] = v.hour * 60 + v.minute);
          }
        },
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: mint,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Text(
                '${times[i] < r.begin ? "次日 " : ""}${["上班", "午休开始", "午休结束", "下班"][i]}',
                style: const TextStyle(color: ink, fontSize: 13),
              ),
              Text(
                clockText(times[i]),
                style: const TextStyle(
                  color: blue,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.remindersOnly ? '打卡提醒' : '打卡设置',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
        ),
        centerTitle: true,
        backgroundColor: paper,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.symmetric(horizontal: Layout.edge),
                children: [
                  if (!widget.remindersOnly) ...[
                    heading('通勤'),
                    group([
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: t('自动通勤', 16),
                        subtitle: t(
                          enabled ? '随打卡记录，无需每日填写' : '设置一次，自动估算往返时间',
                          13,
                          color: grey,
                        ),
                        activeTrackColor: blue,
                        value: enabled,
                        onChanged: saving
                            ? null
                            : (v) => setState(() {
                                enabled = v;
                                discardLegacy = true;
                                error = null;
                              }),
                      ),
                      if (enabled) ...[
                        const Divider(height: 1),
                        DropdownButtonFormField<String>(
                          initialValue: preference,
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            labelText: '出行偏好',
                          ),
                          items: [
                            for (final m in modes.keys)
                              DropdownMenuItem(
                                value: m,
                                child: Text(
                                  m == '自动'
                                      ? '跟随 Apple 地图'
                                      : m == '居家'
                                      ? '居家办公'
                                      : m,
                                ),
                              ),
                          ],
                          onChanged: saving
                              ? null
                              : (m) => setState(() {
                                  preference = m ?? '自动';
                                  error = null;
                                }),
                        ),
                        if (needsPlaces) ...[
                          const Divider(height: 1),
                          field(home, '居住地址', Icons.home_outlined),
                          const Divider(height: 1),
                          field(office, '公司地址', Icons.business_outlined),
                        ],
                      ] else if (r.commute != null) ...[
                        t('旧版通勤估算已停用，开启后改用自动通勤。', 13, color: grey),
                      ],
                      if (!enabled &&
                          (r.home.isNotEmpty || r.office.isNotEmpty))
                        TextButton(
                          onPressed: saving
                              ? null
                              : () => setState(() {
                                  home.clear();
                                  office.clear();
                                  discardLegacy = true;
                                }),
                          child: const Text('清除已保存的地点'),
                        ),
                    ]),
                    if (needsPlaces)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: t(
                          '${r.city.isEmpty ? "建议写上城市" : "当前城市 · ${r.city}"}。可填小区或园区名。保存后在前台自动向 Apple 地图发送城市与两地名称，按作息估算路线，不持续定位。',
                          12,
                          color: grey,
                        ),
                      ),

                    heading('日常作息'),
                    group([
                      Row(
                        children: [
                          timeButton(0),
                          const SizedBox(width: 10),
                          timeButton(3),
                        ],
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          '自动扣除午休',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        value: lunch,
                        onChanged: (v) => setState(() => lunch = v),
                        activeThumbColor: blue,
                      ),
                      if (lunch)
                        Row(
                          children: [
                            timeButton(1),
                            const SizedBox(width: 10),
                            timeButton(2),
                          ],
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          r.valid
                              ? '每日计划工时 ${durationText(r.net)}${lunch ? "  ·  午休 ${r.offset(r.resume) - r.offset(r.pause)} 分钟" : ""}'
                              : '请检查时间顺序，午休应在上下班之间',
                          style: TextStyle(
                            color: r.valid ? ink : danger,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ]),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        '跨夜班自动算到次日。工时、工资换算和打卡提醒随作息更新。',
                        style: TextStyle(fontSize: 12, color: grey),
                      ),
                    ),
                  ],
                  if (widget.remindersOnly) ...[
                    const SizedBox(height: 12),
                    Sea(
                      child: Padding(
                        padding: Layout.inset,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.notifications_active_outlined,
                              color: blue,
                              size: 30,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  t('跟随日常作息', 17),
                                  const SizedBox(height: 4),
                                  t('修改上下班时间后，通知自动调整。', 13),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ] else ...[
                    group([
                      tileRow(
                        Icons.notifications_active_outlined,
                        '打卡提醒',
                        reminders.summary(r),
                        () => setState(() => showReminders = !showReminders),
                      ),
                    ]),
                  ],
                  if (widget.remindersOnly || showReminders)
                    IgnorePointer(
                      ignoring: saving,
                      child: ReminderPanel(
                        r,
                        (v) => setState(() => reminders = v),
                      ),
                    ),
                ],
              ),
            ),
            if (error != null)
              Text(error!, style: const TextStyle(color: danger)),
            Padding(
              padding: Layout.footer,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: blue,
                  minimumSize: Layout.action,
                ),
                onPressed: !r.valid || saving ? null : save,
                child: Text(
                  widget.remindersOnly ? '保存提醒' : '保存设置',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
