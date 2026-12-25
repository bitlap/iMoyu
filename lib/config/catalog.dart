const items = [
  ('📱', '刷短视频', 15, 20, 'video'),
  ('☕️', '咖啡放风', 8, 10, 'coffee'),
  ('💬', '群聊吃瓜', 10, 15, 'chat'),
  ('🛒', '逛购物车', 10, 10, 'shopping'),
  ('🍜', '研究午饭', 5, 5, 'food'),
  ('🌥️', '工位发呆', 5, 10, 'daydream'),
  ('🎮', '偷偷开一局', 20, 25, 'game'),
  ('🏝️', '做旅行攻略', 15, 20, 'trip'),
  ('🕔', '倒数下班', 5, 5, 'countdown'),
  ('📖', '追更小说', 15, 15, 'novel'),
  ('🚽', '带薪蹲坑', 6, 10, 'toilet'),
  ('🧋', '拼单奶茶', 5, 5, 'tea'),
  ('📦', '下楼取快递', 6, 10, 'parcel'),
  ('📝', '偷偷改简历', 15, 20, 'resume'),
  ('🐱', '云吸猫', 8, 10, 'cats'),
  ('🧘', '闭目养神', 10, 15, 'nap'),
  ('🎧', '连环开会', 0, 0, 'calls'),
  ('🧯', '临时救火', 0, 0, 'emergency'),
  ('💻', '埋头赶工', 0, 0, 'sprint'),
  ('🌙', '被迫加班', 0, 0, 'overtime'),
  ('🧱', '搬砖拉满', 0, 0, 'overwork'),
  ('🌀', '反复改稿', 0, 0, 'revisions'),
  ('🍳', '喜提黑锅', 0, 0, 'blame'),
  ('🎂', '老板画饼', 0, 0, 'promises'),
  ('📞', '陪客户聊', 0, 0, 'client'),
  ('⏳', '等人审批', 0, 0, 'approval'),
  ('🚄', '出差赶路', 0, 0, 'travel'),
  ('📊', '赶写周报', 0, 0, 'weekly'),
  ('🤝', '跨部沟通', 0, 0, 'collaborate'),
  ('🪫', '电量告急', 0, 0, 'depleted'),
  ('🏆', '提前交活', 0, 0, 'early'),
  ('🎉', '准点下班', 0, 0, 'ontime'),
  ('🎬', '追剧一集', 25, 40, 'drama'),
  ('📰', '看热搜', 8, 10, 'trends'),
  ('🍪', '茶水间觅食', 5, 5, 'snack'),
  ('🌳', '楼下遛弯', 10, 15, 'walk'),
  ('📈', '看基金', 6, 5, 'fund'),
  ('🛋️', '云看房', 10, 15, 'housing'),
  ('🎧', '听播客', 8, 20, 'podcast'),
  ('🗓️', '盘算年假', 5, 5, 'vacation'),
  ('📸', '精修自拍', 8, 10, 'photo'),
  ('🕵️', '潜水看群', 6, 10, 'lurking'),
  ('🐶', '看狗狗视频', 8, 10, 'dogs'),
  ('🧩', '玩数独', 10, 15, 'sudoku'),
  ('🎫', '蹲演唱会票', 10, 15, 'ticket'),
  ('💰', '算离职存款', 6, 5, 'savings'),
  ('🛍️', '凑单比价', 8, 10, 'compare'),
  ('🥱', '开会走神', 5, 5, 'distracted'),
  ('📝', '临时加需求', 0, 0, 'scope'),
  ('📢', '早会点名', 0, 0, 'meeting'),
  ('🛠️', '线上排障', 0, 0, 'incident'),
  ('🗂️', '整理报表', 0, 0, 'tables'),
  ('🎤', '汇报述职', 0, 0, 'review'),
  ('🧑‍🏫', '带新人', 0, 0, 'mentor'),
  ('☎️', '下班接电话', 0, 0, 'callback'),
  ('📨', '回消息轰炸', 0, 0, 'messages'),
  ('💥', '需求又变了', 0, 0, 'changes'),
  ('🕰️', '周末值班', 0, 0, 'weekend'),
  ('🍱', '边吃边干', 0, 0, 'deskmeal'),
  ('🚌', '通勤堵车', 0, 0, 'traffic'),
  ('🫠', '工位内耗', 0, 0, 'rumination'),
  ('🌟', '收到表扬', 0, 0, 'praise'),
  ('🚀', '项目上线', 0, 0, 'launch'),
  ('🎯', '达成目标', 0, 0, 'goals'),
];
// Legacy numeric IDs stay frozen. New records use the stable key on each item.
const legacyKeys = [
  'video',
  'coffee',
  'chat',
  'shopping',
  'food',
  'daydream',
  'game',
  'trip',
  'countdown',
  'novel',
  'toilet',
  'tea',
  'parcel',
  'resume',
  'cats',
  'nap',
  'calls',
  'emergency',
  'sprint',
  'overtime',
  'overwork',
  'revisions',
  'blame',
  'promises',
  'client',
  'approval',
  'travel',
  'weekly',
  'collaborate',
  'depleted',
  'early',
  'ontime',
  'drama',
  'trends',
  'snack',
  'walk',
  'fund',
  'housing',
  'podcast',
  'vacation',
  'photo',
  'lurking',
  'dogs',
  'sudoku',
  'ticket',
  'savings',
  'compare',
  'distracted',
  'scope',
  'meeting',
  'incident',
  'tables',
  'review',
  'mentor',
  'callback',
  'messages',
  'changes',
  'weekend',
  'deskmeal',
  'traffic',
  'rumination',
  'praise',
  'launch',
  'goals',
];
final _indices = {for (final (i, row) in items.indexed) row.$5: i};
Set<int> decodeActivities(Map? row) {
  final keys = row?['activityKeys'];
  final names = keys is List
      ? keys.whereType<String>()
      : ((row?['items'] as List?) ?? const [])
            .whereType<int>()
            .where((i) => i >= 0 && i < legacyKeys.length)
            .map((i) => legacyKeys[i]);
  return names.map((k) => _indices[k]).whereType<int>().toSet();
}

int fishScore(Iterable<int> selection) =>
    selection.fold<int>(0, (s, i) => s + items[i].$3).clamp(0, 100);
List<int> frequent(Map<String, dynamic> records, String day) {
  final counts = <int, int>{};
  final today = DateTime.parse(day);
  for (final entry in records.entries) {
    final d = today.difference(DateTime.parse(entry.key)).inDays;
    if (d <= 0 || d > 30) continue;
    for (final i in decodeActivities(entry.value)) {
      counts[i] = (counts[i] ?? 0) + 1;
    }
  }
  final ranked = counts.keys.toList()
    ..sort(
      (a, b) => counts[a] == counts[b]
          ? a.compareTo(b)
          : counts[b]!.compareTo(counts[a]!),
    );
  return ranked.take(6).toList();
}
