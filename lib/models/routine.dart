import 'package:imoyu/models/commute.dart';

String clockText(int minute) =>
    '${(minute % 1440 ~/ 60).toString().padLeft(2, "0")}:${(minute % 60).toString().padLeft(2, "0")}';
String durationText(int n) => '${n ~/ 60}小时${n % 60 == 0 ? "" : "${n % 60}分"}';

typedef PlacePoint = ({double lat, double lon, String address});

PlacePoint? readPoint(Object? value) {
  if (value case {'lat': num lat, 'lon': num lon, 'address': String address}) {
    if (lat.abs() <= 90 && lon.abs() <= 180) {
      return (lat: lat.toDouble(), lon: lon.toDouble(), address: address);
    }
  }
  return null;
}

extension PlaceData on PlacePoint {
  Map<String, Object> get data => {'lat': lat, 'lon': lon, 'address': address};
  (double, double) get coordinates => (lat, lon);
}

class Routine {
  final PlacePoint? homePoint, officePoint;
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
      (homePoint != null && officePoint != null
          ? homePoint!.coordinates != officePoint!.coordinates
          : home != office);
  (String?, String, String, String, int, int, PlacePoint?, PlacePoint?)
  get routeKey =>
      (routeMode, city, home, office, begin, finish, homePoint, officePoint);
  int weekdays(DateTime month) {
    final count = DateTime(month.year, month.month + 1, 0).day;
    return [
      for (int i = 1; i <= count; i++)
        if (DateTime(month.year, month.month, i).weekday <= 5) i,
    ].length;
  }

  final Reminders reminders;
  const Routine({
    this.homePoint,
    this.officePoint,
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
    homePoint: readPoint(m['homePoint']),
    officePoint: readPoint(m['officePoint']),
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
    if (homePoint != null) 'homePoint': homePoint!.data,
    if (officePoint != null) 'officePoint': officePoint!.data,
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

List<(DateTime, DateTime)> workWindows(
  Routine plan,
  DateTime base,
  DateTime? start,
  DateTime? end,
) {
  final first = start ?? plan.at(base, plan.begin);
  final last = end ?? plan.at(base, plan.finish);
  if (!first.isBefore(last)) return [];
  if (!plan.lunch) return [(first, last)];
  final lunch = plan.at(base, plan.pause), resume = plan.at(base, plan.resume);
  return [
    if (first.isBefore(lunch)) (first, last.isBefore(lunch) ? last : lunch),
    if (last.isAfter(resume)) (first.isAfter(resume) ? first : resume, last),
  ];
}
