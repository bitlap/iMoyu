import 'dart:async';
import 'dart:convert';

import 'package:imoyu/models/commute.dart';
import 'package:imoyu/models/routine.dart';
import 'package:imoyu/services/native_channel.dart';
import 'package:imoyu/widgets/common/style.dart';
import 'package:imoyu/widgets/settings/reminder_panel.dart';
import 'package:material_ui/material_ui.dart';

class RoutinePage extends StatefulWidget {
  const RoutinePage(
    this.initial, {
    super.key,
    this.detectedCity = '',
    this.remindersOnly = false,
  }) : editingDraft = false;

  const RoutinePage._reminderDraft(this.initial)
    : remindersOnly = true,
      editingDraft = true,
      detectedCity = '';

  final bool editingDraft;
  final String detectedCity;
  final bool remindersOnly;
  final Routine initial;
  @override
  State<RoutinePage> createState() => _RoutinePageState();
}

class _RoutinePageState extends State<RoutinePage> {
  late String home = widget.initial.home, office = widget.initial.office;
  late PlacePoint? homePoint = widget.initial.homePoint,
      officePoint = widget.initial.officePoint;
  bool picking = false;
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
  bool saving = false;
  String? error;
  String get routeCity {
    if (widget.remindersOnly) return widget.initial.city;
    if (home.isEmpty && office.isEmpty) return '';
    final unchanged =
        home == widget.initial.home && office == widget.initial.office;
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
    home: home,
    homePoint: homePoint,
    officePoint: officePoint,
    office: office,
    begin: times[0],
    pause: times[1],
    resume: times[2],
    finish: times[3],
    lunch: lunch,
  );
  Future<void> pick(bool isHome, String title) async {
    if (picking || saving) return;
    picking = true;
    try {
      final value = await nativeChannel.invokeMapMethod<String, dynamic>(
        'pickPlace',
        {
          'title': title,
          'city': routeCity.isEmpty ? widget.detectedCity : routeCity,
        },
      );
      if (!mounted || value == null) return;
      final point = readPoint(value);
      final name = (value['name'] as String).trim();
      if (point == null || name.isEmpty) throw const FormatException();
      setState(() {
        error = null;
        if (isHome) {
          home = name;
          homePoint = point;
        } else {
          office = name;
          officePoint = point;
        }
      });
    } catch (_) {
      if (mounted) setState(() => error = '地图暂时不可用，请稍后重试');
    } finally {
      picking = false;
    }
  }

  Future<void> editReminders() async {
    if (saving || picking) return;
    final snapshot = draft;
    final updated = await Navigator.push<Reminders>(
      context,
      MaterialPageRoute(builder: (_) => RoutinePage._reminderDraft(snapshot)),
    );
    if (mounted && updated != null) {
      setState(() => reminders = updated);
    }
  }

  Future<void> save() async {
    if (widget.editingDraft) {
      Navigator.pop(context, reminders);
      return;
    }
    if (saving) return;
    final value = draft;
    if (!widget.remindersOnly && needsPlaces && !value.autoRoute) {
      setState(() => error = '请在地图中选择两个不同的地点，或关闭自动通勤');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (await nativeChannel.invokeMethod<bool>(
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
    Widget field(bool isHome, String title, IconData icon) {
      final name = isHome ? home : office;
      final address = (isHome ? homePoint : officePoint)?.address ?? '';
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, color: blue, size: 21),
        title: t(title, 15),
        subtitle: Text(
          name.isEmpty
              ? (isHome ? '搜索小区或地标' : '搜索公司或写字楼')
              : [
                  name,
                  if (address.isNotEmpty && address != name) address,
                ].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13, color: name.isEmpty ? grey : blue),
        ),
        trailing: const Icon(Icons.search_rounded, color: blue),
        onTap: saving ? null : () => pick(isHome, title),
      );
    }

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
                          field(true, '居住地址', Icons.home_outlined),
                          const Divider(height: 1),
                          field(false, '公司地址', Icons.business_outlined),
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
                                  home = office = '';
                                  homePoint = officePoint = null;
                                  discardLegacy = true;
                                }),
                          child: const Text('清除已保存的地点'),
                        ),
                    ]),
                    if (needsPlaces)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: t(
                          '点选附近地标即可。搜索时向 Apple 地图发送关键词和所选城市，保存后用两地坐标和作息估算通勤，不持续定位。',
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
                                  t(
                                    widget.editingDraft
                                        ? '完成后，请回到打卡设置点「保存设置」生效。'
                                        : '修改上下班时间后，通知自动调整。',
                                    13,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    IgnorePointer(
                      ignoring: saving,
                      child: ReminderPanel(
                        r,
                        (v) => setState(() => reminders = v),
                      ),
                    ),
                  ] else ...[
                    group([
                      tileRow(
                        Icons.notifications_active_outlined,
                        '打卡提醒',
                        reminders.summary(r),
                        editReminders,
                      ),
                    ]),
                  ],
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
                onPressed: (!r.valid && !widget.editingDraft) || saving
                    ? null
                    : save,
                child: Text(
                  widget.editingDraft
                      ? '完成'
                      : widget.remindersOnly
                      ? '保存提醒'
                      : '保存设置',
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
