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
