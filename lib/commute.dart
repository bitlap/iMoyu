import 'package:flutter/services.dart';

const modes = <String, String>{
  '自动': '🗺️',
  '公共交通': '🚇',
  '步行': '🚶',
  '自行车': '🚲',
  '电动车': '🛵',
  '公交': '🚌',
  '地铁': '🚇',
  '开车': '🚗',
  '打车': '🚕',
  '居家': '🏠',
};

class Commute {
  final String mode;
  final double km, speed;
  final int extra;
  final int? outbound, inbound, mapGo, mapBack;
  final double? backKm, cost;
  final String? queried;
  bool get mapped => mapGo != null && mapBack != null;
  const Commute(
    this.mode,
    this.km,
    this.speed,
    this.extra, {
    this.mapGo,
    this.mapBack,
    this.backKm,
    this.cost,
    this.queried,
    this.outbound,
    this.inbound,
  });
  Commute withReturnFrom(Commute updated) => Commute(
    mode == updated.mode ? mode : '自动',
    km,
    speed,
    extra,
    mapGo: mapGo,
    mapBack: updated.mapBack,
    backKm: updated.backKm,
    queried: updated.queried,
  );
  bool get remote => mode == '居家';
  // Compatibility with estimates already saved by earlier versions.
  int get estimate => remote ? 0 : (km * 60 / speed).ceil() + extra;
  int get go => remote ? 0 : outbound ?? mapGo ?? estimate;
  int get back => remote ? 0 : inbound ?? mapBack ?? estimate;
  int get total => go + back;
  bool get estimated => !remote && (outbound == null || inbound == null);
  String get travelLabel => mode == '自动' ? '地图估时' : mode;
  String get summary => remote
      ? '🏠 居家办公'
      : '${modes[mode] ?? '🗺️'} $travelLabel · 往返${estimated ? "约" : ""} $total 分钟';
  String get line => remote
      ? '今天不用赶路，通勤时间归你了。'
      : total >= 120
      ? '今天的路程，够看完一部电影了。'
      : total >= 60
      ? '工位坐了一天，路上又加了一节课。'
      : '路上少花一分钟，被窝就能多留你一分钟。';
  String leave(int begin) => '${begin < go ? "前一天 " : ""}${time(begin - go)}';
  String arrive(int finish) =>
      '${finish + back >= 1440 ? "次日 " : ""}${time(finish + back)}';
  static String time(int n) =>
      '${(n % 1440 ~/ 60).toString().padLeft(2, "0")}:${(n % 60).toString().padLeft(2, "0")}';
  Map<String, dynamic> get data => {
    'mode': mode,
    'km': km,
    if (!mapped) 'speed': speed,
    if (!mapped) 'extra': extra,
    'mapGo': mapGo,
    'mapBack': mapBack,
    'backKm': backKm,
    'cost': cost,
    'queried': queried,
    'outbound': outbound,
    'inbound': inbound,
  };
  static Commute? read(dynamic m) => m == null
      ? null
      : Commute(
          m['mode'],
          (m['km'] as num).toDouble(),
          (m['speed'] as num?)?.toDouble() ?? 1,
          m['extra'] ?? 0,
          cost: (m['cost'] as num?)?.toDouble(),
          mapGo: m['mapGo'],
          mapBack: m['mapBack'],
          backKm: (m['backKm'] as num?)?.toDouble(),
          queried: m['queried'],
          outbound: m['outbound'],
          inbound: m['inbound'],
        );
}

/// Only these aggregate fields can enter the diary. Place names remain private.
Future<Commute> mapEstimate({
  required String city,
  required String home,
  required String office,
  required String mode,
  required DateTime arrival,
  required DateTime departure,
}) async {
  String place(String value) =>
      city.isEmpty || value.startsWith(city) ? value : '$city $value';
  final route = await const MethodChannel('moyu/poster')
      .invokeMapMethod<String, dynamic>('maps', {
        'home': place(home),
        'office': place(office),
        'mode': mode,
        'arrival': arrival.millisecondsSinceEpoch.toString(),
        'departure': departure.millisecondsSinceEpoch.toString(),
      })
      .timeout(const Duration(seconds: 30));
  if (route == null) throw const FormatException();
  double distance(String key) {
    final n = route[key];
    if (n is! num || !n.isFinite || n <= 0 || n > 2000) {
      throw const FormatException();
    }
    return n.toDouble();
  }

  int minutes(String key) {
    final n = route[key];
    if (n is! int || n < 1 || n > 1440) throw const FormatException();
    return n;
  }

  final detected = route['mode'];
  return Commute(
    mode == '自动' && modes.containsKey(detected) && detected != '居家'
        ? detected as String
        : mode,
    distance('km'),
    1,
    0,
    backKm: distance('backKm'),
    mapGo: minutes('go'),
    mapBack: minutes('back'),
    queried: DateTime.now().toIso8601String(),
  );
}
