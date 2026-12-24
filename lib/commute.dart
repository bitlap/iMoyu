import 'style.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const modes = <String, (String, int, int)>{
  '步行': ('🚶', 5, 0),
  '自行车': ('🚲', 15, 2),
  '电动车': ('🛵', 20, 3),
  '公交': ('🚌', 18, 8),
  '地铁': ('🚇', 30, 10),
  '开车': ('🚗', 25, 5),
  '打车': ('🚕', 25, 4),
  '居家': ('🏠', 0, 0),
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
  bool get remote => mode == '居家';
  int get estimate => remote ? 0 : (km * 60 / speed).ceil() + extra;
  int get go => remote ? 0 : outbound ?? mapGo ?? estimate;
  int get back => remote ? 0 : inbound ?? mapBack ?? estimate;
  int get total => go + back;
  bool get estimated => !remote && (outbound == null || inbound == null);
  String get summary => remote
      ? '🏠 居家办公'
      : '${modes[mode]!.$1} $mode · 往返${estimated ? "约" : ""} $total 分钟';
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
    'speed': speed,
    'extra': extra,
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
          (m['speed'] as num).toDouble(),
          m['extra'],
          cost: (m['cost'] as num?)?.toDouble(),
          mapGo: m['mapGo'],
          mapBack: m['mapBack'],
          backKm: (m['backKm'] as num?)?.toDouble(),
          queried: m['queried'],
          outbound: m['outbound'],
          inbound: m['inbound'],
        );
}

class CommuteEditor extends StatefulWidget {
  final Commute? initial;
  final bool daily;
  final String city, home, office;
  final int begin, finish;
  const CommuteEditor(
    this.initial,
    this.begin,
    this.finish, {
    this.city = '',
    this.home = '',
    this.office = '',
    this.daily = false,
    super.key,
  });
  @override
  State<CommuteEditor> createState() => _Editor();
}

class _Editor extends State<CommuteEditor> {
  late bool auto = widget.initial?.mapped ?? false;
  bool loading = false;
  late Commute? route = widget.initial?.mapped == true ? widget.initial : null;
  String? failure, matched;
  Future<void> query() async {
    final city = widget.city.trim();
    String address(String a) =>
        city.isEmpty || a.startsWith(city) ? a : '$city $a';
    setState(() {
      loading = true;
      failure = null;
      matched = null;
      route = null;
    });
    try {
      final data = await const MethodChannel('moyu/poster')
          .invokeMapMethod<String, dynamic>('maps', {
            'home': address(widget.home),
            'office': address(widget.office),
            'mode': mode,
          })
          .timeout(const Duration(seconds: 30));
      if (!mounted) return;
      if (data == null ||
          data['km'] <= 0 ||
          data['backKm'] <= 0 ||
          data['go'] <= 0 ||
          data['go'] > 1440 ||
          data['back'] <= 0 ||
          data['back'] > 1440) {
        throw const FormatException();
      }
      final stamp = DateTime.now().toString().substring(0, 16);
      final d = (data['km'] as num).toDouble();
      setState(() {
        matched = '${data["from"]} ⇄ ${data["to"]}';
        route = Commute(
          mode,
          d,
          modes[mode]!.$2.toDouble(),
          0,
          mapGo: data['go'],
          mapBack: data['back'],
          backKm: (data['backKm'] as num).toDouble(),
          queried: stamp,
        );
        km.text = d.toStringAsFixed(2);
      });
    } catch (_) {
      if (mounted) setState(() => failure = '地图未返回可用路线。请核对地址或切到手动估时。');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  late String mode = widget.initial?.mode ?? '地铁';
  late final km = TextEditingController(
    text: widget.initial?.km == 0
        ? ''
        : widget.initial?.km.toString().replaceFirst(RegExp(r'\.0$'), '') ?? '',
  );
  late final speed = TextEditingController(
    text: (widget.initial?.speed ?? modes[mode]!.$2).toString().replaceFirst(
      RegExp(r'\.0$'),
      '',
    ),
  );
  late final extra = TextEditingController(
    text: (widget.initial?.extra ?? modes[mode]!.$3).toString(),
  );
  late final fare = TextEditingController(
    text: widget.initial?.cost?.toStringAsFixed(2) ?? '',
  );
  late final go = TextEditingController(
    text: widget.initial?.outbound?.toString() ?? '',
  );
  late final back = TextEditingController(
    text: widget.initial?.inbound?.toString() ?? '',
  );
  @override
  void dispose() {
    for (final c in [km, speed, extra, go, back, fare]) {
      c.dispose();
    }
    super.dispose();
  }

  Commute? get value {
    if (mode == '居家') return const Commute('居家', 0, 0, 0);
    if (fare.text.isNotEmpty &&
        !RegExp(r'^\d{1,5}(\.\d{1,2})?$').hasMatch(fare.text)) {
      return null;
    }
    for (final field in [go, back]) {
      final n = int.tryParse(field.text);
      if (field.text.isNotEmpty && (n == null || n < 0 || n > 1440)) {
        return null;
      }
    }
    if (auto) {
      final r = route;
      if (r == null) return null;
      return Commute(
        mode,
        r.km,
        r.speed,
        0,
        mapGo: r.mapGo,
        mapBack: r.mapBack,
        backKm: r.backKm,
        queried: r.queried,
        cost: double.tryParse(fare.text),
        outbound: int.tryParse(go.text),
        inbound: int.tryParse(back.text),
      );
    }
    if (widget.daily &&
        km.text.trim().isEmpty &&
        go.text.isNotEmpty &&
        back.text.isNotEmpty) {
      return Commute(
        mode,
        0,
        modes[mode]!.$2.toDouble(),
        0,
        cost: double.tryParse(fare.text),
        outbound: int.parse(go.text),
        inbound: int.parse(back.text),
      );
    }
    final d = double.tryParse(km.text),
        v = double.tryParse(speed.text),
        x = int.tryParse(extra.text);
    if (d == null ||
        v == null ||
        x == null ||
        !d.isFinite ||
        !v.isFinite ||
        v < 1 ||
        d <= 0 ||
        d > 2000 ||
        v > 500 ||
        x < 0 ||
        x > 720 ||
        d * 60 / v + x > 1440) {
      return null;
    }
    return Commute(
      mode,
      d,
      v,
      x,
      cost: double.tryParse(fare.text),
      outbound: int.tryParse(go.text),
      inbound: int.tryParse(back.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = value;
    Widget field(
      String label,
      TextEditingController ctrl,
      String unit, {
      bool decimal = false,
      String? hint,
    }) => TextField(
      controller: ctrl,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: unit,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderSide: BorderSide.none,
          borderRadius: BorderRadius.circular(15),
        ),
      ),
    );
    Widget pair(Widget a, Widget b) => Row(
      children: [
        Expanded(child: a),
        const SizedBox(width: 10),
        Expanded(child: b),
      ],
    );
    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(
        backgroundColor: paper,
        title: Text(
          widget.daily ? '本次通勤' : '常用通勤',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: Layout.page,
                children: [
                  Container(
                    padding: Layout.inset,
                    decoration: BoxDecoration(
                      color: skyBlue,
                      borderRadius: BorderRadius.circular(Layout.radius),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c?.summary ?? (auto ? '查询地图，估算往返时间' : '填写距离，估算往返时间'),
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          c == null
                              ? (auto
                                    ? '按当前出发时间分别估算去程和回程。'
                                    : '按常用路线估算，不读取具体地址。')
                              : c.remote
                              ? c.line
                              : '去程 ${c.go} 分钟   ·   回程 ${c.back} 分钟',
                          style: const TextStyle(color: ink, fontSize: 15),
                        ),
                        if (c != null && !c.remote) ...[
                          const Divider(height: 22),
                          Text(
                            '按作息  ${c.leave(widget.begin)} 出门   /   ${c.arrive(widget.finish + (widget.finish < widget.begin ? 1440 : 0))} 到家',
                            style: const TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  heading('通勤方式'),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 4,
                    mainAxisExtent: 68,
                    crossAxisSpacing: Layout.small,
                    mainAxisSpacing: Layout.small,
                    children: [
                      for (final entry in modes.entries)
                        Material(
                          animationDuration: Motion.timing(context),
                          color: mode == entry.key ? mint : Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: mode == entry.key
                                  ? blue
                                  : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(() {
                              if (loading || mode == entry.key) return;
                              route = null;
                              matched = null;
                              failure = null;
                              mode = entry.key;
                              speed.text = entry.value.$2.toString();
                              extra.text = entry.value.$3.toString();
                            }),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  entry.value.$1,
                                  style: const TextStyle(fontSize: 24),
                                ),
                                Text(
                                  entry.key,
                                  style: TextStyle(
                                    color: entry.key == mode ? blue : ink,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (mode != '居家') ...[
                    const SizedBox(height: 16),
                    ChoiceBar(
                      '手动估时',
                      '地图自动估时',
                      auto,
                      loading
                          ? null
                          : (flag) => setState(() {
                              auto = flag;
                              failure = null;
                            }),
                    ),
                    if (auto) ...[
                      heading('Apple 地图'),
                      if (widget.home.trim().isEmpty ||
                          widget.office.trim().isEmpty)
                        const Text('请先在打卡设置填写居住地址和公司地址。也可以直接切到手动估时。')
                      else ...[
                        Text(
                          '${widget.home} ⇄ ${widget.office}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '点查询会向 Apple 地图发送城市和起终点。按查询时的出发时间估算双向，保存后沿用到下次查询。${{"地铁": "使用公共交通，可能包含公交。", "公交": "使用公共交通，可能包含地铁。", "电动车": "以骑行路线近似。", "打车": "按驾车路线估算，不含等车。"}[mode] ?? ""}',
                          style: const TextStyle(fontSize: 13, color: grey),
                        ),
                        OutlinedButton.icon(
                          onPressed: loading ? null : query,
                          icon: const Icon(Icons.route_outlined),
                          label: Text(loading ? '查询中…' : '查询往返路线'),
                        ),
                        if (failure != null)
                          Text(failure!, style: const TextStyle(color: danger)),
                        if (matched != null) Text('请核对匹配地点  $matched'),
                        if (route case final Commute r)
                          Text(
                            '去程 ${r.km.toStringAsFixed(1)} km · 回程 ${r.backKm?.toStringAsFixed(1)} km\n${r.queried} 查询',
                            style: const TextStyle(color: grey),
                          ),
                      ],
                    ] else ...[
                      heading('单程路线'),
                      field('实际路线距离', km, '公里', decimal: true, hint: '例如 12.5'),
                      const SizedBox(height: Layout.gap),
                      pair(
                        field('平均速度', speed, 'km/h', decimal: true),
                        field('额外耗时', extra, '分钟'),
                      ),
                      const SizedBox(height: 9),
                      const Text(
                        '路程 ÷ 均速，向上取整到分钟，再加步行、等车或停车时间。默认参数可改，不含实时路况。',
                        style: TextStyle(color: grey, fontSize: 13),
                      ),
                    ],
                    heading('往返支出（选填）'),
                    field(
                      '交通费、油费及停车费合计',
                      fare,
                      '元',
                      decimal: true,
                      hint: '留空不计入支出统计',
                    ),
                    if (fare.text.isNotEmpty &&
                        !RegExp(r'^\d{1,5}(\.\d{1,2})?$').hasMatch(fare.text))
                      t('请填写非负金额，最多两位小数', 13, color: danger),
                    if (widget.daily) ...[
                      heading('实际用时（选填）'),
                      pair(
                        field('上班', go, '分钟', hint: '按估算'),
                        field('下班', back, '分钟', hint: '按估算'),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '手动模式下填齐两程可不填距离。单程没走填 0，留空用估算。仅本次生效。',
                        style: TextStyle(color: grey, fontSize: 13),
                      ),
                    ],
                    if (c == null &&
                        (!auto && km.text.isNotEmpty || auto && route != null))
                      const Text(
                        '请核对距离、速度和分钟数。单程应在 24 小时以内。',
                        style: TextStyle(color: danger),
                      ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: Layout.footer,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: blue,
                  minimumSize: Layout.action,
                ),
                onPressed: c == null ? null : () => Navigator.pop(context, c),
                child: Text(
                  widget.daily ? '保存本次通勤' : '使用此方案',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
