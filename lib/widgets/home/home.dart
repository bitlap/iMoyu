import 'dart:async';
import 'dart:convert';

import 'package:imoyu/config/features.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/services.dart';
import 'package:imoyu/config/catalog.dart';
import 'package:imoyu/models/commute.dart';
import 'package:imoyu/models/day_note.dart';
import 'package:imoyu/models/day_review.dart';
import 'package:imoyu/models/journal_entry.dart';
import 'package:imoyu/models/pressure.dart';
import 'package:imoyu/models/routine.dart';
import 'package:imoyu/services/journal_store.dart';
import 'package:imoyu/services/maps.dart';
import 'package:imoyu/services/native_channel.dart';
import 'package:imoyu/services/reminders.dart';
import 'package:imoyu/services/weather.dart';
import 'package:imoyu/widgets/common/brand.dart';
import 'package:imoyu/widgets/common/style.dart';
import 'package:imoyu/widgets/journal/calendar.dart';
import 'package:imoyu/widgets/journal/review_text.dart';
import 'package:imoyu/widgets/journal/sleep_card.dart';
import 'package:imoyu/widgets/journal/weekly_page.dart';
import 'package:imoyu/widgets/settings/routine_page.dart';
import 'package:imoyu/widgets/settings/screen.dart';
import 'package:imoyu/widgets/settings/support.dart';
import 'package:imoyu/widgets/share/poster.dart';
import 'package:material_ui/material_ui.dart';

part 'checkin.dart';
part 'overview.dart';
part 'sheets.dart';
part 'auto_commute.dart';
part 'auto_weather.dart';
part 'management.dart';
part 'sleep_view.dart';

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
      final action = await nativeChannel.invokeMethod<String>('takePunch');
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
  bool pendingRoute = false, routing = false, routeFailed = false;
  DateTime? retryRoute;
  int routeVersion = 0;
  Commute? get trip {
    if (customTrip || end != null) return dailyTrip;
    if (routine.routeMode == '居家') return const Commute('居家', 0, 0, 0);
    return dailyTrip;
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
    final cancelPending = pendingRoute && routine.routeKey != value.routeKey;
    setState(() {
      if (routine.routeKey != value.routeKey) {
        resetRoute();
        pendingRoute = false;
      }
      routine = value;
      if (!remindersOnly && end == null) pinned = start == null ? null : value;
    });
    if (!remindersOnly) {
      if (start != null && (end == null || cancelPending)) persist();
      syncRoute();
    }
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
    nativeChannel.setMethodCallHandler((call) async {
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
      final raw = await nativeChannel.invokeMethod<String>('loadRoutine');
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
            await nativeChannel.invokeMethod<bool>('sleepEnabled') == true;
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
        resetRoute();
        day = k;
        final r = records[k];
        start = DateTime.tryParse(r?['start'] ?? '');
        end = DateTime.tryParse(r?['end'] ?? '');
        city = r?['city'] ?? '';
        dailyTrip = Commute.read(r?['trip']);
        customTrip = r?['customTrip'] == true;
        pendingRoute = r?['pendingRoute'] == true;
        if (end == null && !customTrip && !routine.autoRoute) dailyTrip = null;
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
    syncRoute();
  }

  Map<String, dynamic> dayData(Map? before) {
    final raw = <String, dynamic>{
      if ((start != null || customTrip) && trip != null) 'trip': trip!.data,
      if (customTrip) 'customTrip': true,
      if (pendingRoute && start != null && trip == null) 'pendingRoute': true,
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
      if (routine.routeMode == '居家' &&
          start != null &&
          dailyTrip == null &&
          (end == null || records[day]?['end'] == null)) {
        dailyTrip = const Commute('居家', 0, 0, 0);
      }
      pendingRoute =
          start != null &&
          routine.autoRoute &&
          dailyTrip == null &&
          (end == null || pendingRoute || records[day]?['end'] == null);
      if (pendingRoute) syncRoute();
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
    nativeChannel.setMethodCallHandler(null);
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

  double salary = 0;
  int get days => plan.weekdays(DateTime.parse(day));
  double get hours => plan.net / 60;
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
