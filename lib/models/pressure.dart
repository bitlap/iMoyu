// Product heuristics for a daily reflection, not a validated scale.
const factors = <String, (int, int)>{
  '临时救火': (0, 22),
  '埋头赶工': (0, 16),
  '搬砖拉满': (0, 15),
  '赶写周报': (0, 6),
  '临时加需求': (0, 15),
  '线上排障': (0, 18),
  '整理报表': (0, 4),
  '需求又变了': (0, 12),
  '反复改稿': (0, 14),
  '项目上线': (0, 10),
  '连环开会': (1, 14),
  '陪客户聊': (1, 6),
  '等人审批': (1, 5),
  '跨部沟通': (1, 8),
  '早会点名': (1, 4),
  '汇报述职': (1, 12),
  '带新人': (1, 6),
  '回消息轰炸': (1, 16),
  '被迫加班': (2, 24),
  '出差赶路': (2, 10),
  '下班接电话': (2, 12),
  '周末值班': (2, 20),
  '边吃边干': (2, 14),
  '通勤堵车': (2, 8),
  '喜提黑锅': (3, 20),
  '老板画饼': (3, 8),
  '电量告急': (3, 18),
  '工位内耗': (3, 20),
  '提前交活': (-1, 0),
  '准点下班': (-1, 0),
  '收到表扬': (-1, 0),
  '达成目标': (-1, 0),
};

class Pressure {
  static const labels = ['任务赶工', '沟通协调', '休息被占', '情绪消耗'];
  static const tips = [
    '先问清哪件最急，插单时也确认哪件可以顺延。',
    '把待确认的问题列在一起，约个时间一次聊完。',
    '给下一顿饭留段空档，先把工作消息放一放。',
    '把需要别人决定的事写下来，别全留给自己扛。',
  ];
  final parts = List.filled(4, 0);
  final names = List.generate(4, (_) => <String>[]);
  final positives = <String>[];
  Pressure(Iterable<String> states) {
    for (final name in states.toSet()) {
      final f = factors[name];
      if (f == null) continue;
      final (k, v) = f;
      if (k < 0) {
        positives.add(name);
        continue;
      }
      parts[k] = (parts[k] + v).clamp(0, 35);
      names[k].add(name);
    }
  }
  Pressure.fromSnapshot(Map data) {
    for (int i = 0; i < 4; i++) {
      parts[i] = data['parts'][i];
      names[i].addAll((data['sources'][i] as List).cast<String>());
    }
    positives.addAll((data['positives'] as List).cast<String>());
    _frozen = true;
    _saved = data['pressure'];
  }
  bool _frozen = false;
  int? _saved;
  int? get score => _frozen
      ? _saved
      : names.every((v) => v.isEmpty) && positives.isEmpty
      ? null
      : parts.reduce((a, b) => a + b).clamp(0, 100);
  int get top => parts.indexOf(parts.reduce((a, b) => a > b ? a : b));
  String get level => switch (score) {
    null => '待评估',
    0 => '未记录压力源',
    < 25 => '较轻',
    < 50 => '中等',
    < 75 => '较高',
    _ => '很高',
  };
  String get advice => switch (score) {
    null => '勾选「牛马时刻」，看看今天的压力从哪来。',
    0 => '今天有好事值得记录。如果也有烦心事，可以继续勾选。',
    _ => tips[top],
  };
}
