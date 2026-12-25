import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:imoyu/services/native_channel.dart';
import 'package:imoyu/widgets/common/brand.dart';
import 'package:imoyu/widgets/common/style.dart';
import 'package:material_ui/material_ui.dart';

class Poster extends StatefulWidget {
  const Poster({
    super.key,
    required this.date,
    required this.rank,
    required this.score,
    required this.quote,
    required this.fish,
    required this.work,
    required this.minutes,
    this.amount,
    this.city = "",
  });
  final String date, rank, quote, city;
  final String? amount;
  final int score, fish, work, minutes;
  @override
  State<Poster> createState() => _PosterState();
}

class _PosterState extends State<Poster> {
  final card = GlobalKey();
  static const bridge = nativeChannel;
  bool showCity = false, showMoney = false, waiting = false;
  void notice(String s) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
    }
  }

  Future<void> send(bool save) async {
    if (waiting) return;
    setState(() => waiting = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final boundary =
          card.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(
        pixelRatio: 1080 / boundary.size.width,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (!mounted) return;
      final ok = await bridge.invokeMethod<bool>(
        save ? 'save' : 'share',
        bytes!.buffer.asUint8List(),
      );
      if (!save || !mounted) return;
      if (ok != true) {
        notice('保存失败，请检查相册添加权限和可用空间');
        return;
      }
      final open = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: t('图片已保存', 21),
          content: const Text('打开微信，在朋友圈从相册选择刚保存的鉴定图，也可以发给好友。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('完成'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('打开微信'),
            ),
          ],
        ),
      );
      if (open == true && await bridge.invokeMethod<bool>('wechat') != true) {
        notice('无法打开微信，图片已存入相册');
      }
    } catch (_) {
      notice('图片处理失败，请稍后重试');
    } finally {
      if (mounted) setState(() => waiting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget;
    Widget stat(String val, String title) => Expanded(
      child: Column(
        children: [
          FittedBox(child: t(val, 21, w: FontWeight.w900)),
          t(title, 12, color: grey),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: t('分享鉴定图', 19),
        centerTitle: true,
        backgroundColor: paper,
      ),
      body: SafeArea(
        child: ListView(
          padding: Layout.page,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: RepaintBoundary(
                key: card,
                child: Sea(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            t('摸鱼鱼', 17, w: FontWeight.w900),
                            const Spacer(),
                            t(a.date, 13),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  t('今日摸鱼指数', 14),
                                  FittedBox(
                                    child: t(
                                      '${a.score} 分',
                                      46,
                                      w: FontWeight.w900,
                                    ),
                                  ),
                                  Container(
                                    decoration: box(apricot),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    child: FittedBox(
                                      child: t(a.rank, 17, w: FontWeight.w900),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: AspectRatio(
                                aspectRatio: 1.2,
                                child: FittedBox(
                                  child: CustomPaint(
                                    size: const Size(168, 140),
                                    painter: Fish(),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        Container(
                          decoration: box(Colors.white),
                          padding: const EdgeInsets.symmetric(
                            vertical: 19,
                            horizontal: 10,
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  stat('${a.fish} 项', '摸鱼行为'),
                                  stat('${a.work} 项', '牛马时刻'),
                                  stat('${a.minutes} 分钟', '摸鱼时长'),
                                ],
                              ),
                              if (showMoney)
                                t('带薪摸鱼约 ${a.amount}', 17, color: blue),
                              const Divider(height: 30),
                              t(a.quote, 15),
                            ],
                          ),
                        ),
                        const SizedBox(height: 17),
                        t(
                          showCity ? '📍 ${a.city} · 工资照旧，快乐另算。' : '工资照旧，快乐另算。',
                          13,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (a.city.isNotEmpty)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: t('展示城市 · ${a.city}', 15),
                subtitle: t('具体打卡时间始终隐藏', 12, color: grey),
                value: showCity,
                onChanged: waiting ? null : (v) => setState(() => showCity = v),
                activeThumbColor: blue,
              ),
            if (a.amount != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: t('展示带薪摸鱼金额', 15),
                subtitle: t('月薪和行为明细始终隐藏', 12, color: grey),
                value: showMoney,
                onChanged: waiting
                    ? null
                    : (v) => setState(() => showMoney = v),
                activeThumbColor: blue,
              )
            else
              Padding(
                padding: const EdgeInsets.all(16),
                child: t('图片已隐藏具体行为', 14, color: grey),
              ),
            FilledButton.icon(
              onPressed: waiting ? null : () => send(false),
              style: FilledButton.styleFrom(
                backgroundColor: blue,
                minimumSize: Layout.action,
              ),
              icon: const Icon(Icons.ios_share_rounded),
              label: t('分享图片 · 微信好友', 16, color: Colors.white),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: waiting ? null : () => send(true),
              style: OutlinedButton.styleFrom(minimumSize: Layout.action),
              icon: const Icon(Icons.download_rounded, color: ink),
              label: t('保存到相册 · 发朋友圈', 16),
            ),
            const SizedBox(height: Layout.gap),
            Center(child: t('在系统分享面板选择微信，或保存后手动发布', 12, color: grey)),
          ],
        ),
      ),
    );
  }
}
