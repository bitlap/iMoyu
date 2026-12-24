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
  final Commute? commute;
  final Reminders reminders;
  const Routine({
    this.commute,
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
    'commute': commute?.data,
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
  late Commute? commute = widget.initial.commute;
  late Reminders reminders = widget.initial.reminders;
  late bool lunch = widget.initial.lunch;
  bool saving = false;
  String? error;
  Routine get draft => Routine(
    reminders: reminders,
    commute: commute,
    city: widget.remindersOnly
        ? widget.initial.city
        : widget.initial.city.isNotEmpty &&
              home.text == widget.initial.home &&
              office.text == widget.initial.office
        ? widget.initial.city
        : widget.detectedCity,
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
    final value = draft;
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
            if (commute?.mapped == true) setState(() => commute = null);
          },
          enabled: !saving,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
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
                    heading('常用地点'),
                    group([
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.location_on_outlined,
                          color: blue,
                        ),
                        title: const Text('通勤城市'),
                        trailing: Text(
                          r.city.isEmpty ? '随定位获取' : r.city,
                          style: const TextStyle(color: blue),
                        ),
                      ),
                      const Divider(height: 1),
                      field(home, '居住地址', Icons.home_outlined),
                      const Divider(height: 1),
                      field(office, '公司地址', Icons.business_outlined),
                    ]),
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        '地址选填，可只写小区或园区名。本机保存，主动查询路线时会发送给 Apple 地图。',
                        style: TextStyle(fontSize: 12, color: grey),
                      ),
                    ),
                    heading('通勤方案'),
                    group([
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          commute?.summary ?? '设置通勤方式与距离',
                          style: const TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Text(
                          commute == null
                              ? '按常用路线自动估时'
                              : commute!.remote
                              ? '不计通勤时间'
                              : '去程 ${commute!.km.toStringAsFixed(1)} 公里 · ${commute!.leave(r.begin)} 出门',
                          style: const TextStyle(fontSize: 13),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () async {
                          final v = await Navigator.push<Commute>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CommuteEditor(
                                commute,
                                r.begin,
                                r.finish,
                                city: r.city,
                                home: r.home,
                                office: r.office,
                              ),
                            ),
                          );
                          if (v != null && mounted) setState(() => commute = v);
                        },
                      ),
                      if (commute != null)
                        TextButton(
                          onPressed: () => setState(() => commute = null),
                          child: const Text('移除常用方案'),
                        ),
                    ]),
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
                        '下班早于上班按次日计算。作息用于快捷补卡和工时统计，工资条的计薪工时单独设置。',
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
                  ] else
                    heading('打卡提醒'),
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
