import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:imoyu/models/day_note.dart';

Future<(String, String)> fetchSky(String city) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  Future<dynamic> read(Uri url) async {
    final request = await client.getUrl(url);
    final response = await request.close();
    if (response.statusCode != 200) {
      throw const HttpException('weather unavailable');
    }
    return jsonDecode(await utf8.decoder.bind(response).join());
  }

  Future<(String, String)> query() async {
    final name = city.trim().replaceFirst(RegExp(r'市$'), '');
    if (name.isEmpty) throw const FormatException();
    final found = await read(
      Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
        'name': name,
        'count': '5',
        'language': 'zh',
      }),
    );
    final match = (found['results'] as List).firstWhere(
      (v) =>
          v['name'].toString().replaceFirst(RegExp(r'市$'), '').toLowerCase() ==
          name.toLowerCase(),
    );
    final data = await read(
      Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': '${match["latitude"]}',
        'longitude': '${match["longitude"]}',
        'current': 'temperature_2m,weather_code',
      }),
    );
    final now = data['current'];
    final time = DateTime.parse('${now["time"]}Z').toLocal();
    if (DateTime.now().difference(time).abs() > const Duration(hours: 2)) {
      throw const FormatException('stale');
    }
    return (
      skyFor(now['weather_code'] as int),
      '${(now["temperature_2m"] as num).round()}°C · ${time.toIso8601String().substring(11, 16)}',
    );
  }

  try {
    return await query().timeout(const Duration(seconds: 12));
  } finally {
    client.close(force: true);
  }
}
