part of 'main.dart';

extension _Sheets on _Home {
  Future<void> note() async {
    var feeling = mood;
    final originalDay = day;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          Widget options() => GridView.count(
            physics: const NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            crossAxisCount: 4,
            mainAxisExtent: 68,
            crossAxisSpacing: Layout.small,
            mainAxisSpacing: Layout.small,
            children: [
              for (final v in feelings)
                Builder(
                  builder: (_) {
                    final on = v == feeling;
                    return Semantics(
                      selected: on,
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => update(() => feeling = on ? '' : v),
                        child: Ink(
                          decoration: box(on ? mint : paper, 14).copyWith(
                            border: Border.all(
                              color: on ? blue : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              t(v.split(' ').first, 23),
                              t(v.split(' ').last, 13, color: on ? blue : ink),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          );
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                t('今天过得怎么样？', 23, w: FontWeight.w900),
                const SizedBox(height: 16),
                options(),
                const SizedBox(height: Layout.gap),
                t('再点可取消。只影响日记点评，不改分数，也不会出现在分享图里。', 13, color: grey),
                const SizedBox(height: 18),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: blue,
                    minimumSize: Layout.action,
                  ),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: t('记下今天', 16, color: Colors.white),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (saved == true && mounted && day == originalDay) {
      change(() => mood = feeling);
      persist();
    }
  }

  void pressureDetails(Pressure p) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    builder: (ctx) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 40),
      children: [
        t('工作压力怎么算？', 21, w: FontWeight.w900),
        const SizedBox(height: 10),
        t(
          '按勾选的工作状态累加，每项只算一次。每类最多 35 分，总分最高 100 分。摸鱼、工资、城市和打卡时长不计分。好事单独记录，不抵消压力。',
          14,
          color: grey,
        ),
        const SizedBox(height: Layout.gap),
        t('0 分未记录压力源，1–24 较轻，25–49 中等，50–74 较高，75–100 很高。', 14),
        for (int k = 0; k < 4; k++) ...[
          const Divider(height: 26),
          t('${Pressure.labels[k]}   ${p.parts[k]} / 35', 16),
          for (final name in p.names[k])
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: t(name, 14),
              trailing: t('+${factors[name]!.$2}', 14),
            ),
          if (p.names[k].isEmpty) t('未勾选', 13, color: grey),
        ],
        const SizedBox(height: Layout.gap),
        t('分值是为打工日记设计的估算，只供自我回顾，以你的实际感受为准。', 13, color: grey),
      ],
    ),
  );
  Widget pressureCard(Pressure p, {bool full = false}) {
    final value = p.score;
    final color = value == null
        ? grey
        : value < 25
        ? blue
        : value < 50
        ? warningInk
        : danger;
    void details() => pressureDetails(p);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(Layout.radius),
      child: InkWell(
        onTap: details,
        borderRadius: BorderRadius.circular(Layout.radius),
        child: Padding(
          padding: EdgeInsets.all(full ? 18 : 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  t('工作压力', 17, w: FontWeight.w800),
                  const SizedBox(width: 5),
                  const Icon(Icons.info_outline_rounded, size: 16, color: grey),
                  const Spacer(),
                  t(
                    value == null || value == 0
                        ? p.level
                        : '$value / 100 · ${p.level}',
                    16,
                    color: color,
                  ),
                ],
              ),
              if (full && value != null && value > 0) ...[
                const SizedBox(height: 10),
                for (int k = 0; k < 4; k++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        t(Pressure.labels[k], 14),
                        const SizedBox(width: 12),
                        Expanded(
                          child: LinearProgressIndicator(
                            value: p.parts[k] / 35,
                            minHeight: 9,
                            borderRadius: BorderRadius.circular(10),
                            backgroundColor: paper,
                            color: pressureColors[k],
                          ),
                        ),
                        SizedBox(
                          width: 33,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: t('${p.parts[k]}', 14),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                t(
                  '主要压力源 · ${p.names[p.top].join("、")}',
                  14,
                  w: FontWeight.w800,
                ),
              ],
              const SizedBox(height: 6),
              t(p.advice, 13, color: grey),
              if (full && p.positives.isNotEmpty) ...[
                const SizedBox(height: 8),
                t('今日好事  ${p.positives.join("、")}', 14, color: blue),
              ],
              if (full) ...[
                const Divider(height: 20),
                t('仅按勾选状态估算 · 点此查看计分明细', 12, color: grey),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void rules() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 2, 22, 34),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          t('摸鱼指数怎么算？', 22, w: FontWeight.w900),
          const SizedBox(height: 10),
          t('每个摸鱼行为每天只计一次，按卡片分值相加，最多 100 分。改时长只影响金额和占比。', 14, color: grey),
          for (final (i, x) in [0, 1, 20, 40, 60, 80].indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: mint,
                child: t('$x', 14, color: blue),
              ),
              title: t(rankFor(x).$1, 15),
              trailing: t(
                '${['0', '1–19', '20–39', '40–59', '60–79', '80–100'][i]} 分',
                14,
                color: grey,
              ),
            ),
          const Divider(),
          t('工作压力单独计分', 17),
          const SizedBox(height: 8),
          t(
            '赶工、沟通、休息被占和情绪消耗，每类上限 35 分，共计最高 100 分。心情与手机用量不参与打分。仅供娱乐和自我回顾。',
            14,
            color: grey,
          ),
        ],
      ),
    ),
  );
  void privacy() => privacyMoyu(context);

  Future<void> edit({bool time = false}) async {
    String clean(double n) => n.toString().replaceFirst(RegExp(r'\.0$'), '');
    final values = time
        ? ['$minutes']
        : [salary == 0 ? '' : clean(salary), clean(days), clean(hours)];
    final labels = time ? ['今日摸鱼总分钟数'] : ['月薪（元）', '每月工作天数', '每天工作小时'];
    String? error;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          final nums = values.map((x) => double.tryParse(x) ?? 0).toList();
          final valid =
              nums.every((x) => x.isFinite && x > 0) &&
              (time
                  ? int.tryParse(values.first) != null && nums.first <= limit
                  : nums[0] <= 99999999 &&
                        nums[1] <= 31 &&
                        nums[1] >= 1 &&
                        nums[2] <= 24 &&
                        nums[2] >= 1);
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              24,
              4,
              24,
              36 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                t(time ? '校准摸鱼时长' : '我的工资条', 24, w: FontWeight.w900),
                const SizedBox(height: 8),
                t(
                  time
                      ? '按勾选项预估 $estimate 分钟。时间重叠可手动调整，重新勾选摸鱼行为后恢复估算。'
                      : '按实际排班粗算时薪，工资只在本次体验中使用。',
                  14,
                  color: grey,
                ),
                for (int i = 0; i < values.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: TextFormField(
                      initialValue: values[i],
                      keyboardType: TextInputType.numberWithOptions(
                        decimal: !time,
                      ),
                      onChanged: (v) => refresh(() {
                        values[i] = v.trim();
                        error = null;
                      }),
                      decoration: InputDecoration(
                        labelText: labels[i],
                        hintText: i == 0 ? '例如 12000' : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                if (error != null)
                  t(error!, 14, color: danger)
                else if (valid && !time)
                  t(
                    '日薪 ${money(nums[0] / nums[1])}   ·   时薪 ${money(nums[0] / nums[1] / nums[2])}',
                    15,
                    color: blue,
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: blue,
                    minimumSize: Layout.action,
                  ),
                  onPressed: () {
                    if (!valid) {
                      refresh(
                        () => error = time
                            ? '请输入 1–$limit 的整数'
                            : '请填写正数，月薪低于一亿，天数 1–31，工时 1–24',
                      );
                      return;
                    }
                    change(() {
                      if (time) {
                        actual = nums.first.toInt();
                        persist();
                      } else {
                        salary = nums[0];
                        days = nums[1];
                        hours = nums[2];
                        actual = actual?.clamp(0, limit);
                        persist();
                      }
                    });
                    Navigator.pop(ctx);
                  },
                  child: t(time ? '确认时长' : '算算我的身价', 16, color: Colors.white),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
