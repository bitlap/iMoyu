import 'dart:convert';
import 'dart:io';

const skies = [
  '☀️ 晴天',
  '🌤️ 多云',
  '☁️ 阴天',
  '🌧️ 下雨',
  '⛈️ 雷雨',
  '❄️ 下雪',
  '🌫️ 有雾',
  '💨 大风',
];
const feelings = [
  '🥳 开心',
  '😌 平静',
  '🤩 期待',
  '😴 困倦',
  '🫠 疲惫',
  '😤 烦躁',
  '😟 焦虑',
  '😔 低落',
];
String skyFor(int code) => switch (code) {
  0 => skies[0],
  1 || 2 => skies[1],
  3 => skies[2],
  45 || 48 => skies[6],
  71 || 73 || 75 || 77 || 85 || 86 => skies[5],
  95 || 96 || 99 => skies[4],
  51 ||
  53 ||
  55 ||
  56 ||
  57 ||
  61 ||
  63 ||
  65 ||
  66 ||
  67 ||
  80 ||
  81 ||
  82 => skies[3],
  _ => throw const FormatException('unknown weather'),
};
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

String dayLine(String sky, String mood, int? score, String fallback) {
  final s = skies.indexOf(sky), m = feelings.indexOf(mood);
  if (s < 0 && m < 0) return fallback;
  final heavy = (score ?? 0) >= 50;
  if ((s == 3 || s == 4) && m == 4) return '雨点在加班，你的电量已经下班了。';
  if (s == 0 && m == 7) return '外面很晴，你也可以有自己的阴天。';
  if (s == 3 && m == 0) return '今天的雨只淋到了伞，没淋到好心情。';
  final prefix = s < 0
      ? ''
      : [
          '窗外放晴，',
          '云在慢慢走，',
          '天空调低了亮度，',
          '窗外下着雨，',
          '窗外自带鼓点，',
          '雪花在打卡，',
          '远处有点雾，',
          '风在赶路，',
        ][s];
  final tail = m < 0
      ? (heavy ? '忙完这阵，给自己留个空档。' : '今天也给自己留点空白。')
      : [
          heavy ? '这么忙还能开心，这份快乐得记下来。' : '今天的快乐不用走审批。',
          '心里很稳，按自己的节奏来。',
          '下班后的盼头已经提前打卡。',
          '眼皮先提交了下班申请。',
          heavy ? '今天够忙了，剩下的明天再排。' : '电量见底，今天就不额外加戏了。',
          '烦心的消息可以晚几分钟再回。',
          '先做手上这一件，别把明天也背上。',
          '今天不必硬凑一个笑脸。',
        ][m];
  return prefix + tail;
}
