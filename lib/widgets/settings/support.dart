import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:imoyu/config/features.dart';
import 'package:flutter/services.dart';
import 'package:imoyu/services/native_channel.dart';
import 'package:imoyu/widgets/common/brand.dart';
import 'package:imoyu/widgets/common/style.dart';
import 'package:material_ui/material_ui.dart';

abstract final class Support {
  static const name = '摸鱼鱼';
  static const email = 'dreamylost@outlook.com';
  static const wechat = 'naive_dddd';
  static const channel = nativeChannel;

  static Future<Map<String, String>> info() async {
    try {
      return await channel.invokeMapMethod<String, String>('appInfo') ?? {};
    } on PlatformException {
      return {};
    } on MissingPluginException {
      return {};
    }
  }

  static Future<bool> open(String method, [String? value]) async {
    try {
      return await channel.invokeMethod<bool>(method, value) == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static String? matchingId(Map data, String bundle) {
    if (bundle.isEmpty || data['results'] is! List) return null;
    for (final row in data['results']) {
      if (row is Map &&
          row['bundleId'] == bundle &&
          row['trackId'] is int &&
          row['trackId'] > 0) {
        return row['trackId'].toString();
      }
    }
    return null;
  }

  // Only look up this build's identifier after an explicit rating tap.
  static Future<String?> lookup() async {
    final metadata = await info();
    final id = metadata['bundle'];
    if (id == null || id.isEmpty) throw const FormatException();
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    Future<String?> resolve() async {
      final url = Uri.https('itunes.apple.com', '/lookup', {
        'bundleId': id,
        'country': metadata['region'] ?? 'CN',
      });
      final response = await (await client.getUrl(url)).close();
      if (response.statusCode != 200) {
        throw const HttpException('Store unavailable');
      }
      return matchingId(
        jsonDecode(await utf8.decoder.bind(response).join()) as Map,
        id,
      );
    }

    try {
      return await resolve().timeout(const Duration(seconds: 8));
    } finally {
      client.close(force: true);
    }
  }
}

void _notice(BuildContext context, String message) {
  if (context.mounted) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

Future<void> _copy(BuildContext context, String value, String label) async {
  try {
    await Clipboard.setData(ClipboardData(text: value));
    if (context.mounted) _notice(context, '$label已复制');
  } on PlatformException {
    if (context.mounted) _notice(context, '复制失败，请稍后再试');
  }
}

void _page(BuildContext context, Widget child) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => child));
void aboutMoyu(BuildContext context) => _page(context, const AboutMoyu());
void privacyMoyu(BuildContext context) => _page(context, const PolicyPage());
void guideMoyu(BuildContext context) => _page(context, const GuidePage());

Future<void> feedbackMoyu(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  builder: (ctx) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        t('意见反馈', 22, w: FontWeight.w800),
        const SizedBox(height: 8),
        t('欢迎反馈问题或提出建议。', 14, color: grey),
        const SizedBox(height: 18),
        Material(
          color: paper,
          borderRadius: BorderRadius.circular(Layout.radius),
          child: Padding(
            padding: Layout.inset,
            child: Column(
              children: [
                for (final (i, label, value) in const [
                  (0, '邮箱', Support.email),
                  (1, '微信号', Support.wechat),
                ]) ...[
                  if (i > 0) const Divider(height: 24),
                  Row(
                    children: [
                      Icon(
                        i == 0
                            ? Icons.mail_outline_rounded
                            : Icons.chat_bubble_outline_rounded,
                        color: blue,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            t(label, 13, color: grey),
                            SelectableText(
                              value,
                              style: const TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: '复制$label',
                        icon: const Icon(
                          Icons.copy_rounded,
                          color: blue,
                          size: 20,
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _copy(context, value, label);
                        },
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        t('邮件仅预填应用名和版本，请勿附上隐私信息。', 13, color: grey),
        const SizedBox(height: 18),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: Layout.action),
          onPressed: () async {
            final ok = await Support.open('feedbackMail', Support.email);
            if (!ok && ctx.mounted) {
              Navigator.pop(ctx);
              if (context.mounted) {
                await _copy(context, Support.email, '未能打开邮件，反馈邮箱');
              }
            }
          },
          icon: const Icon(Icons.outgoing_mail),
          label: const Text('邮件反馈'),
        ),
      ],
    ),
  ),
);

Future<void> reviewMoyu(
  BuildContext context, {
  Future<String?> Function() lookup = Support.lookup,
}) async {
  final feedback = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => ReviewSheet(lookup),
  );
  if (feedback == true && context.mounted) await feedbackMoyu(context);
}

class ReviewSheet extends StatefulWidget {
  final Future<String?> Function() lookup;
  const ReviewSheet(this.lookup, {super.key});
  @override
  State<ReviewSheet> createState() => _ReviewState();
}

class _ReviewState extends State<ReviewSheet> {
  String? status;
  @override
  void initState() {
    super.initState();
    go();
  }

  Future<void> go() async {
    try {
      final id = await widget.lookup();
      if (!mounted) return;
      if (id == null) {
        setState(() => status = '当前地区暂未找到摸鱼鱼的商店页面。你可以通过「意见反馈」提出建议。');
        return;
      }
      final ok = await Support.open('writeReview', id);
      if (!mounted) return;
      if (ok) {
        Navigator.pop(context);
        return;
      }
      setState(() => status = '暂时无法打开 App Store，请稍后重试。');
    } catch (_) {
      if (mounted) setState(() => status = '暂时无法连接 App Store，请检查网络后重试。');
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        t('给摸鱼鱼评分', 21, w: FontWeight.w800),
        const SizedBox(height: 14),
        if (status == null)
          const Center(child: CircularProgressIndicator.adaptive())
        else ...[
          t(status!, 15, color: grey),
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: Layout.action),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('意见反馈'),
          ),
          Center(
            child: TextButton(
              onPressed: () {
                setState(() => status = null);
                go();
              },
              child: const Text('重新查询'),
            ),
          ),
        ],
      ],
    ),
  );
}

class AboutMoyu extends StatelessWidget {
  const AboutMoyu({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('关于摸鱼鱼')),
    body: SafeArea(
      child: FutureBuilder<Map<String, String>>(
        future: Support.info(),
        builder: (ctx, snapshot) {
          final version = snapshot.data?['version'] ?? '';
          return ListView(
            padding: Layout.page,
            children: [
              Sea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 22),
                  child: Column(
                    children: [
                      const CustomPaint(size: Size(124, 104), painter: Fish()),
                      const SizedBox(height: 8),
                      t(Support.name, 25, w: FontWeight.w800),
                      t('工资照旧，快乐另算', 14),
                      const SizedBox(height: 10),
                      if (version.isNotEmpty) t('版本 $version', 13, color: blue),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              groupCard([
                tileRow(
                  Icons.menu_book_outlined,
                  '使用指南',
                  '',
                  () => guideMoyu(context),
                ),
                tileRow(
                  Icons.privacy_tip_outlined,
                  '隐私政策',
                  '',
                  () => privacyMoyu(context),
                ),
                tileRow(
                  Icons.code_rounded,
                  '开源许可',
                  'Flutter 与第三方组件',
                  () => showLicensePage(
                    context: context,
                    applicationName: Support.name,
                    applicationVersion: version,
                    applicationIcon: const CustomPaint(
                      size: Size(72, 60),
                      painter: Fish(),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              groupCard([
                tileRow(
                  Icons.chat_bubble_outline_rounded,
                  '意见反馈',
                  '',
                  () => feedbackMoyu(context),
                ),
                tileRow(
                  Icons.star_outline_rounded,
                  '给我们评分',
                  '',
                  () => reviewMoyu(context),
                  color: coral,
                ),
              ]),
            ],
          );
        },
      ),
    ),
  );
}

class PolicyPage extends StatelessWidget {
  const PolicyPage({super.key});
  static const sections = [
    (
      '日记与工资',
      '打卡、城市、天气、心情、通勤和行为明细保存在本机。常用地址、作息和提醒单独保存。月薪只在本次使用期间参与换算。评分仅供个人回顾。',
    ),
    (
      '睡眠与作息',
      '在「我的 → 睡眠与作息」开启后，仅查询 Apple 健康中的睡眠记录。结果只在本机临时展示，不参与评分、导出或分享。关闭后停止读取，系统授权可在「健康」中管理。',
    ),
    (
      '位置与天气',
      '允许定位后，使用期间获取大致位置并解析城市，不保存定位坐标。天气查询向 Open-Meteo 发送城市名，并使用城市中心坐标获取天气。拒绝定位仍可打卡。',
    ),
    (
      '通勤路线',
      '搜索时向 Apple 地图发送关键词和所选城市。选中的地点和坐标保存在本机。开启自动通勤并保存后，在前台向 Apple 地图发送起终点坐标或旧版地址、出行偏好与计划时间，估算往返用时。可用附近地标代替门牌号。关闭后停止查询，已有日记保留。',
    ),
    if (screenTimeEnabled)
      (
        '屏幕使用时间',
        '查看系统报告时请求授权。应用筛选保存在本机，使用量由系统报告扩展展示，不写入日记或分享图。可在 iOS 的「屏幕使用时间」中撤销授权。',
      ),
    (
      '通知与快捷打卡',
      '开启提醒时请求通知权限。按星期在本机安排通知，锁屏可能显示上下班时间。可在打卡提醒中关闭。快捷打卡只记录所选的上下班动作。',
    ),
    (
      '相册、分享与导出',
      '保存鉴定图时请求添加照片权限。分享图默认隐藏城市和金额，不含地址、月薪及行为明细。导出的日记文件含城市、心情、通勤费用和打卡记录，请谨慎选择接收方。',
    ),
    (
      '评价与反馈',
      '点「给我们评分」时，向 Apple 查询应用标识对应的商店条目。邮件反馈只预填应用名和版本，内容由你确认发送。复制联系方式时才写入剪贴板。',
    ),
    ('删除数据', '可在「我的 → 数据管理」删除单日或清空日记。作息和地址需在打卡设置中另行修改，已分享、导出的副本不会同步删除。'),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('隐私政策')),
    body: SafeArea(
      child: ListView(
        padding: Layout.page,
        children: [
          Sea(
            child: Padding(
              padding: Layout.inset,
              child: Row(
                children: [
                  const Icon(Icons.shield_outlined, size: 30, color: blue),
                  const SizedBox(width: 12),
                  Expanded(child: t('日记存本机，无需注册。', 16)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          groupCard([
            tileRow(Icons.settings_outlined, '管理系统权限', '定位、通知与相册', () async {
              final ok = await Support.open('appSettings');
              if (!ok && context.mounted) {
                _notice(context, '请打开 iOS 设置，搜索「摸鱼鱼」');
              }
            }),
          ]),
          for (final (title, text) in sections) ...[
            heading(title),
            Text(
              text,
              style: const TextStyle(fontSize: 15, height: 1.6, color: ink),
            ),
          ],
        ],
      ),
    ),
  );
}

class GuidePage extends StatelessWidget {
  const GuidePage({super.key});
  static const topics = [
    ('怎么快速上下班打卡？', '在「我的 → 打卡设置」填写作息。首页即可打卡，打错可撤销或修改。夜班下班时间早于上班时按次日计算。'),
    ('如何提前收到提醒？', '在「我的 → 打卡提醒」开启上班或下班提醒，设置提前分钟数和星期，保存后生效。遇到调休记得修改重复日期。'),
    (
      '怎么添加锁屏小组件？',
      'iOS 17 起，长按锁屏 → 自定 → 锁定屏幕 → 轻点时钟下方的组件栏，找到「摸鱼鱼」。单格可选上班或下班，双格「摸鱼鱼打卡」同时显示两个按钮。iOS 16 起也能在快捷指令中搜索摸鱼鱼。',
    ),
    (
      '怎么记录行为和压力？',
      '点底栏加号，搜索或勾选行为。摸鱼分和压力分独立统计，常用行为来自之前 30 天。多件事同时发生时，可以手动校准总分钟。',
    ),
    if (screenTimeEnabled)
      ('手机用量会自动算摸鱼吗？', '不会。授权后在「用量」查看系统报告，再选择希望记录的行为。工作时段按打卡和作息划分，扣除午休。'),
    (
      '怎么开启自动通勤？',
      '在「我的 → 打卡设置」开启自动通勤，依次点居住地址和公司地址，搜索小区或公司，点地图标记或列表选中后保存。默认由 Apple 地图推荐路线，也能指定常用方式。地图暂不可用时会自动重试，打卡不受影响。',
    ),
    ('怎么查看通勤成本？', '在「我的 → 打工周报」查看。用月薪和计划工时换算通勤时间价值。地图不提供实际车费，旧记录中的支出会单独保留。'),
    ('怎么分享到微信？', '生成鉴定书后点「分享鉴定图」，从系统分享面板选择微信。也可以先保存到相册，再从朋友圈选择图片。'),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('使用指南')),
    body: SafeArea(
      child: ListView(
        padding: Layout.page,
        children: [
          for (final (title, body) in topics)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(Layout.radius),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  shape: const Border(),
                  collapsedShape: const Border(),
                  title: t(title, 15),
                  childrenPadding: Layout.inset,
                  children: [
                    Text(
                      body,
                      style: const TextStyle(
                        color: grey,
                        fontSize: 15,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
