import 'dart:async';

import 'package:imoyu/models/routine.dart';

import 'package:imoyu/models/commute.dart';
import 'package:imoyu/services/native_channel.dart';

/// Only these aggregate fields can enter the diary. Place names remain private.
Future<Commute> mapEstimate({
  PlacePoint? homePoint,
  PlacePoint? officePoint,
  required String city,
  required String home,
  required String office,
  required String mode,
  required DateTime arrival,
  required DateTime departure,
}) async {
  String place(String value) =>
      city.isEmpty || value.startsWith(city) ? value : '$city $value';
  final route = await nativeChannel
      .invokeMapMethod<String, dynamic>('maps', {
        'home': place(home),
        'office': place(office),
        if (homePoint != null) ...{
          'homeLat': homePoint.lat.toString(),
          'homeLon': homePoint.lon.toString(),
        },
        if (officePoint != null) ...{
          'officeLat': officePoint.lat.toString(),
          'officeLon': officePoint.lon.toString(),
        },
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
