import 'support.dart';
import 'sleep.dart';

import 'package:flutter/foundation.dart' show setEquals;

import 'brand.dart';
import 'journal_store.dart';
import 'catalog.dart';
export 'catalog.dart';
import 'style.dart';
import 'screen.dart';
import 'commute.dart';
import 'routine.dart';

import 'day_note.dart';
import 'pressure.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

part 'calendar.dart';
part 'reflection.dart';
part 'sleep_view.dart';
part 'insights.dart';
part 'management.dart';
part 'poster.dart';
part 'overview.dart';
part 'sheets.dart';
part 'checkin.dart';
part 'auto_weather.dart';

void main() => runApp(
  MaterialApp(
    title: '摸鱼鱼',
    debugShowCheckedModeBanner: false,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    locale: const Locale('zh', 'CN'),
    supportedLocales: const [Locale('zh', 'CN')],
    theme: moyuTheme(),
    home: const Home(),
  ),
);

class Home extends StatefulWidget {
  const Home({super.key, this.weather = fetchSky});
  final Future<(String, String)> Function(String) weather;
  @override
  State<Home> createState() => _Home();
}

class _Home extends State<Home> {
  final store = JournalStore();
  bool managing = false;
  bool consuming = false;
  Future<void> consumePunch() async {
    if (!ready || !mounted || consuming || managing) return;
    consuming = true;
    try {
      final action = await routineChannel.invokeMethod<String>('takePunch');
      if (!mounted || action == null || managing) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
      switchPage(0);
      refreshDay();
      final fresh = end != null && day != keyOf(DateTime.now());
      if ((action == 'in' && (start == null || fresh)) ||
          (action == 'out' && start != null && end == null)) {
        punch();
      } else {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(content: Text(start == null ? '请先上班打卡' : '本次已打卡，未重复记录')),
          );
      }
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    } finally {
      consuming = false;
    }
  }

  void change(VoidCallback action) => setState(action);
  Map<String, dynamic> records = {};
  String sky = '', mood = '', weatherInfo = '';
  Commute? dailyTrip;
  bool customTrip = false;
  Commute? get trip => customTrip || end != null && dailyTrip != null
      ? dailyTrip
      : routine.commute;
  Future<void> editTrip() async {
    final original = day;
    final result = await Navigator.push<Commute>(
      context,
      MaterialPageRoute(
        builder: (_) => CommuteEditor(
          trip,
          plan.begin,
          plan.finish,
          daily: true,
          city: routine.city.isEmpty ? city : routine.city,
          home: routine.home,
          office: routine.office,
        ),
      ),
    );
    if (!mounted || result == null || day != original) return;
    setState(() {
      dailyTrip = result;
      customTrip = true;
    });
    persist();
  }

  Widget tripBar() {
    final c = trip;
    return InkWell(
      onTap: ready ? editTrip : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                c?.summary ?? '🚇 记录本次通勤',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ),
            if (c != null && !c.remote)
              t(
                start == null
                    ? '${c.leave(plan.begin)} 出门'
                    : end == null
                    ? '回程 ${c.back} 分'
                    : '${c.arrive(end!.hour * 60 + end!.minute)} 到家',
                12,
                color: grey,
              ),
            const Icon(Icons.chevron_right_rounded, size: 20, color: grey),
          ],
        ),
      ),
    );
  }

  Widget tripReport(Commute c) {
    final total = elapsed + c.total;
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: box(Colors.white),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          t(c.summary, 17, w: FontWeight.w800),
          if (!c.remote) ...[
            const SizedBox(height: 8),
            t('去程 ${c.go} 分钟   ·   回程 ${c.back} 分钟', 14),
          ],
          if (end != null && total > 0) ...[
            const SizedBox(height: 8),
            t('在岗含休息 + 通勤  ${durationText(total)}', 14),
            if (salary > 0)
              t(
                '按日薪折算约 ${money(salary / days * 60 / total)} / 小时',
                14,
                color: blue,
              ),
          ],
          const SizedBox(height: 8),
          t(c.line, 13, color: grey),
        ],
      ),
    );
  }

  Routine routine = const Routine();
  Routine? pinned;
  Routine get plan => pinned ?? routine;
  int get rest => start == null
      ? 0
      : plan.rest(start!, end ?? DateTime.now()).clamp(0, elapsed);
  int get net => elapsed - rest;
  String? reminderIssue;
  Future<void> schedule({bool feedback = false}) async {
    final snapshot = routine;
    final result = await ReminderSync.apply(snapshot);
    if (!mounted || snapshot != routine) return;
    final issue = result == 'ok'
        ? null
        : result == 'denied'
        ? '系统通知已关闭，请在设置中开启'
        : '通知计划未同步，请重新保存提醒';
    if (reminderIssue != issue) setState(() => reminderIssue = issue);
    if (feedback) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              issue ?? (snapshot.reminders.enabled ? '打卡提醒已更新' : '打卡提醒已关闭'),
            ),
          ),
        );
    }
  }

  Future<void> configure({bool remindersOnly = false}) async {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    final old = routine;
    final value = await Navigator.push<Routine>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            RoutinePage(old, detectedCity: city, remindersOnly: remindersOnly),
      ),
    );
    if (value == null || !mounted) return;
    setState(() {
      routine = value;
      if (!remindersOnly && end == null) pinned = start == null ? null : value;
    });
    if (!remindersOnly) persist();
    if (remindersOnly || value.reminders.enabled || old.reminders.enabled) {
      await schedule(feedback: true);
    }
  }

  String city = '';
  DateTime? start, end;
  late Timer tick;
  late AppLifecycleListener listener;
  bool sleepEnabled = false;
  bool ready = false;
  late String day;
  String keyOf(DateTime v) => v.toIso8601String().substring(0, 10);
  String hm(DateTime? v) =>
      v == null ? '--:--' : v.toIso8601String().substring(11, 16);
  int get elapsed => start == null
      ? 0
      : (end ?? DateTime.now()).difference(start!).inMinutes.clamp(0, 1440);
  String get span => '${elapsed ~/ 60}小时${elapsed % 60}分';
  String get ratio => minutes > elapsed
      ? '请核对摸鱼时长'
      : '占在岗 ${(100 * minutes / elapsed).toStringAsFixed(1)}%';
  @override
  void initState() {
    super.initState();
    day = keyOf(DateTime.now());
    routineChannel.setMethodCallHandler((call) async {
      if (call.method == 'punchReady') await consumePunch();
    });
    listener = AppLifecycleListener(
      onResume: () {
        consumePunch();
        if (ready && routine.reminders.enabled) schedule();
        if (weatherBlocked) nextWeather = null;
        refreshDay();
      },
    );
    tick = Timer.periodic(const Duration(minutes: 1), (_) => refreshDay());
    load();
  }

  String? readError;
  Future<void> load() async {
    try {
      final rows = await store.load();
      if (!mounted) return;
      bool migrated = false;
      for (final raw in rows.values) {
        if (raw['snapshot'] == null) {
          raw['snapshot'] = scoreSnapshot(raw);
          migrated = true;
        }
      }
      if (migrated) await store.write(rows);
      records = rows;
    } on MissingPluginException {
      // Widget tests can run without the iOS host.
    } catch (_) {
      if (mounted) setState(() => readError = '打卡记录读取失败，已暂停写入以保护本机数据');
      return;
    }
    try {
      final raw = await routineChannel.invokeMethod<String>('loadRoutine');
      if (raw != null && mounted) {
        routine = Routine.read(jsonDecode(raw));
        // Also reconcile an empty schedule after an interrupted disable.
        schedule();
      }
    } on MissingPluginException {
      // No native storage in headless tests.
    } catch (_) {
      if (mounted) setState(() => readError = '设置读取失败，已暂停写入以保护本机数据');
      return;
    }
    if (mounted) {
      try {
        sleepEnabled =
            await routineChannel.invokeMethod<bool>('sleepEnabled') == true;
      } catch (_) {
        sleepEnabled = false;
      }
      if (!mounted) return;
      ready = true;
      refreshDay(restore: true);
      consumePunch();
    }
  }

  void refreshDay({bool restore = false}) {
    if (!ready || !mounted) return;
    final now = DateTime.now(),
        today = keyOf(now),
        yesterday = keyOf(DateTime(now.year, now.month, now.day - 1));
    final prev = records[yesterday];
    final previous = DateTime.tryParse(prev?['start'] ?? '');
    final overnight =
        previous != null &&
        (prev["end"] != null || now.difference(previous).inMinutes < 1440) &&
        (prev['end'] == null ||
            (prev['end'].toString().startsWith(today) &&
                records[today] == null));
    final k = overnight ? yesterday : today;
    setState(() {
      if (k != day || restore) {
        day = k;
        final r = records[k];
        start = DateTime.tryParse(r?['start'] ?? '');
        end = DateTime.tryParse(r?['end'] ?? '');
        city = r?['city'] ?? '';
        dailyTrip = Commute.read(r?['trip']);
        customTrip = r?['customTrip'] == true;
        pinned = r?['plan'] == null ? null : Routine.read(r['plan']);
        sky = r?['sky'] ?? '';
        mood = r?['mood'] ?? '';
        weatherInfo = r?['weatherInfo'] ?? '';
        chosen
          ..clear()
          ..addAll(decodeActivities(r));
        actual = r?['minutes'];
        report = false;
      }
    });
    syncWeather();
  }

  Map<String, dynamic> dayData(Map? before) {
    final raw = <String, dynamic>{
      if ((start != null || customTrip) && trip != null) 'trip': trip!.data,
      if (customTrip) 'customTrip': true,
      'city': city,
      if (pinned != null) 'plan': pinned!.times,
      'sky': sky,
      'mood': mood,
      'weatherInfo': weatherInfo,
      if (weatherInfo.isNotEmpty) 'weatherAuto': true,
      'start': start?.toIso8601String(),
      'end': end?.toIso8601String(),
      'activityKeys': [for (final i in chosen) items[i].$5],
      'schema': 2,
      'minutes': actual,
      'totalMinutes': minutes,
    };
    final same =
        before != null &&
        before['snapshot'] != null &&
        setEquals(decodeActivities(before), chosen);
    raw['snapshot'] = same ? before['snapshot'] : scoreSnapshot(raw);
    return raw;
  }

  Future<void> persist() async {
    if (!ready || managing) return;
    if (!customTrip) {
      dailyTrip = end == null ? null : dailyTrip ?? routine.commute;
    }
    final before = records[day];
    records[day] = dayData(before);
    try {
      await store.write(records, day: day);
    } on MissingPluginException {
      // Widget tests can run without the iOS host.
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('未能保存本次记录')));
      }
    }
  }

  bool weatherBusy = false, weatherBlocked = false;
  DateTime? nextWeather;
  String? weatherDay;

  final search = TextEditingController();
  @override
  void dispose() {
    routineChannel.setMethodCallHandler(null);
    tick.cancel();
    listener.dispose();
    search.dispose();
    super.dispose();
  }

  int page = 0;
  void switchPage(int target) {
    FocusScope.of(context).unfocus();
    setState(() {
      report = false;
      page = target;
      if (target != 4) {
        search.clear();
        busy = false;
      }
    });
  }

  final chosen = <int>{};
  bool busy = false, report = false;

  double salary = 0, days = 22, hours = 8;
  int? actual;
  int get limit => (hours * 60).round();
  int get estimate =>
      chosen.fold<int>(0, (sum, i) => sum + items[i].$4).clamp(0, limit);
  int get minutes => (actual ?? estimate).clamp(0, limit);
  double get rate => salary / days / hours;
  String money(num x) => '¥${x.toStringAsFixed(2)}';
  @override
  Widget build(BuildContext context) {
    if (readError == null) return overview(context);
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 40, color: blue),
              const SizedBox(height: 16),
              Text(readError!, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () {
                  setState(() => readError = null);
                  load();
                },
                child: const Text('重新读取'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
