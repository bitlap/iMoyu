part of 'home.dart';

extension _SleepSettings on _Home {
  Future<void> configureSleep() async {
    final enable = !sleepEnabled;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      useSafeArea: true,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            t('睡眠与作息', 23, w: FontWeight.w900),
            const SizedBox(height: 16),
            t('按醒来日期展示当天最长的一段睡眠。用睡眠记录的起止时间估算入睡和醒来，实际起床可能更晚。', 15),
            const SizedBox(height: 12),
            t(
              '仅从 Apple 健康读取睡眠，不写入日记、不参与评分，不随图片或文件导出。没有数据时，请在「健康」中检查睡眠记录和读取权限。',
              14,
              color: grey,
            ),
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: enable ? blue : danger,
                minimumSize: Layout.action,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: t(
                enable ? '连接 Apple 健康' : '停止读取睡眠',
                16,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      final active = await nativeChannel.invokeMethod<bool>('setSleep', enable);
      if (!mounted) return;
      if (active != enable) throw StateError('sleep');
      change(() => sleepEnabled = enable);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('暂时无法更新睡眠设置，请检查设备是否支持 Apple 健康。')),
        );
      }
    }
  }
}
