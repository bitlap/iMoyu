part of 'home.dart';

extension _Overview on _Home {
  Widget overview(BuildContext context) {
    final n = DateTime.parse(day),
        date = '${n.month}月${n.day}日   星期${"一二三四五六日"[n.weekday - 1]}';
    final pressure = Pressure(chosen.map((i) => items[i].$2));
    final score = fishScore(chosen);
    final work = chosen.where((i) => items[i].$3 == 0).length,
        fish = chosen.length - work;
    final (rank, quote) = rankFor(score);
    late final review = DayReview(
      JournalEntry(day, dayData(records[day])),
      records: records,
      hourly: rate,
    );
    final art = CustomPaint(size: const Size(168, 140), painter: Fish());

    final amount = rate * minutes / 60;
    Widget wallet() => Material(
      color: honey,
      borderRadius: BorderRadius.circular(Layout.radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(Layout.radius),
        onTap: () => edit(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              t('💰', 23),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    t(
                      salary == 0 ? '填工资，算算摸鱼值多少钱' : '带薪摸鱼  ${money(amount)}',
                      17,
                      w: FontWeight.w800,
                    ),
                    t(
                      salary == 0
                          ? '解锁奶茶、饭钱和假期换算'
                          : '时薪 ${money(rate)}  ·  每分钟 ${money(rate / 60)}',
                      12,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: ink),
            ],
          ),
        ),
      ),
    );
    Widget duration() => TextButton(
      onPressed: fish > 0 ? () => edit(time: true) : null,
      child: t('${actual == null ? "约" : ""}$minutes 分钟 ✎', 14, color: blue),
    );
    Widget conversion(String emoji, String label, String value, String sub) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              t(emoji, 25),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    t(label, 15),
                    t(sub, 12, color: grey),
                  ],
                ),
              ),
              t(value, 17, color: blue, w: FontWeight.w800),
            ],
          ),
        );
    final query = search.text.trim().toLowerCase();
    const aliases = {
      '带薪蹲坑': '厕所 上厕所 拉屎 如厕',
      '被迫加班': '996 熬夜',
      '偷偷改简历': '跳槽 求职 找工作',
      '闭目养神': '睡觉 午睡',
      '刷短视频': '抖音 快手',
      '群聊吃瓜': '微信 八卦 聊天',
      '线上排障': '修bug',
      '连环开会': '会议',
      '早会点名': '会议 开会',
      '开会走神': '会议',
      '看基金': '股票 理财',
      '楼下遛弯': '散步',
      '反复改稿': '改方案 修改',
      '工位内耗': '焦虑 崩溃',
    };
    final common = frequent(records, day);
    final hits = [
      for (final (i, a) in items.indexed)
        if (query.isEmpty
            ? (a.$3 == 0) == busy
            : ('${a.$1} ${a.$2} ${aliases[a.$2] ?? ""} ${a.$3 == 0 ? "工作 牛马" : "摸鱼"}')
                  .contains(query))
          i,
    ];
    Widget tile(int i) {
      final a = items[i], on = chosen.contains(i);
      return Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          onTap: () => change(() {
            if (a.$3 > 0) actual = null;
            if (!chosen.add(i)) chosen.remove(i);
            persist();
          }),
          child: AnimatedContainer(
            duration: Motion.timing(context),
            curve: Motion.curve,
            padding: const EdgeInsets.all(12),
            decoration: box(on ? mint : Colors.white, 17).copyWith(
              border: Border.all(color: on ? blue : Colors.white, width: 1.6),
            ),
            child: Row(
              children: [
                t(a.$1, 26),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(fit: BoxFit.scaleDown, child: t(a.$2, 15)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: t(
                          a.$3 == 0
                              ? (factors[a.$2]!.$2 == 0
                                    ? '今日好事'
                                    : '压力 +${factors[a.$2]!.$2}')
                              : '+${a.$3} 分',
                          12,
                          color: on ? blue : grey,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  on ? Icons.check_circle_rounded : Icons.circle_outlined,
                  size: 19,
                  color: on ? blue : mutedLine,
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget scoreBanner() => Sea(
      child: Padding(
        padding: Layout.inset,
        child: Row(
          children: [
            Expanded(
              flex: 11,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  t('今日摸鱼指数', 15),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: FittedBox(
                          child: t(
                            chosen.isEmpty ? '—' : '$score',
                            51,
                            w: FontWeight.w900,
                          ),
                        ),
                      ),
                      t(' / 100', 14, color: blue),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: box(apricot),
                    child: t(
                      chosen.isEmpty ? '等你来记录' : rank,
                      14,
                      w: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 10,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 142),
                child: FittedBox(child: art),
              ),
            ),
          ],
        ),
      ),
    );
    Widget dashboard() {
      Widget metric(String label, String val, VoidCallback tap, Color color) =>
          Expanded(
            child: InkWell(
              onTap: tap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 2,
                  vertical: 14,
                ),
                child: Column(
                  children: [
                    FittedBox(
                      child: t(val, 19, color: color, w: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    t(label, 12, color: grey),
                  ],
                ),
              ),
            ),
          );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => change(() => report = true),
            child: scoreBanner(),
          ),
          const SizedBox(height: Layout.gap),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(Layout.radius),
            child: Row(
              children: [
                metric(
                  '摸鱼时长',
                  fish == 0 ? '待记录' : '${actual == null ? "约" : ""}$minutes 分',
                  () => fish > 0 ? edit(time: true) : switchPage(4),
                  blue,
                ),
                metric(
                  '工作压力',
                  pressure.score == null ? '待评估' : '${pressure.score} 分',
                  () => change(() {
                    page = 4;
                    busy = true;
                    search.clear();
                  }),
                  coral,
                ),
                metric(
                  '带薪摸鱼',
                  salary == 0 ? '设置工资' : money(amount),
                  () => edit(),
                  ink,
                ),
              ],
            ),
          ),
          const SizedBox(height: Layout.gap),
          clockCard(),
          const SizedBox(height: Layout.gap),
          groupCard([
            tileRow(
              Icons.edit_note_rounded,
              '今天干了啥？',
              chosen.isEmpty
                  ? '勾选行为，生成今天的摸鱼鉴定书'
                  : '摸鱼 $fish 项  ·  牛马时刻 $work 项',
              () => switchPage(4),
            ),
            tileRow(
              Icons.auto_awesome_rounded,
              '生成摸鱼鉴定书   →',
              review.entry.hasData ? review.headline : '查看点评、压力来源与通勤成本',
              () => change(() => report = true),
              color: coral,
            ),
          ]),
          const SizedBox(height: Layout.gap),
          weekStrip(records, day, () => switchPage(2), context),
          const SizedBox(height: 12),
          groupCard([
            tileRow(Icons.insights_rounded, '打工周报', '回顾压力、工时和通勤成本', weekly),
          ]),
        ],
      );
    }

    Widget personal() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Sea(
          child: Padding(
            padding: Layout.inset,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      t('我的打工日记', 19, w: FontWeight.w800),
                      const SizedBox(height: 8),
                      t(
                        '已经记录 ${records.entries.where((v) => JournalEntry(v.key, v.value).hasData).length} 天',
                        15,
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 100, height: 82, child: FittedBox(child: art)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        groupCard([
          tileRow(Icons.schedule_rounded, '打卡设置', '自动通勤、作息与午休', configure),
          tileRow(
            Icons.notifications_active_outlined,
            '打卡提醒',
            reminderIssue ?? routine.reminders.summary(routine),
            () => configure(remindersOnly: true),
          ),
          tileRow(
            Icons.account_balance_wallet_outlined,
            '我的工资条',
            salary > 0 ? '已填写 · 本次使用有效' : '只填月薪，自动换算时薪',
            () => edit(),
            color: coral,
          ),
        ]),
        const SizedBox(height: 16),
        groupCard([
          if (screenTimeEnabled)
            tileRow(
              Icons.query_stats_rounded,
              '屏幕使用时间',
              '查看授权说明，按工作时段统计',
              () => switchPage(1),
            ),
          tileRow(
            Icons.bedtime_outlined,
            '睡眠与作息',
            sleepEnabled ? '已开启 · 在健康中管理读取权限' : '连接 Apple 健康，查看入睡和醒来时间',
            configureSleep,
          ),
          tileRow(Icons.help_outline_rounded, '评分规则', '摸鱼指数与压力分分别计算', rules),
          tileRow(Icons.insights_rounded, '打工周报', '压力趋势与通勤成本', weekly),
          tileRow(Icons.bolt_rounded, '锁屏小组件与快捷打卡', '查看添加步骤与快捷指令', shortcuts),
          tileRow(Icons.storage_rounded, '数据管理', '查看、导出与删除日记', manage),
          tileRow(Icons.shield_outlined, '隐私政策', '数据使用与系统权限', privacy),
        ]),
        heading('帮助与支持'),
        groupCard([
          tileRow(
            Icons.menu_book_outlined,
            '使用指南',
            '',
            () => guideMoyu(context),
          ),
          tileRow(
            Icons.chat_bubble_outline_rounded,
            '意见反馈',
            '',
            () => feedbackMoyu(context),
          ),
          tileRow(
            Icons.star_border_rounded,
            '给我们评分',
            '',
            () => reviewMoyu(context),
            color: coral,
          ),
          tileRow(
            Icons.info_outline_rounded,
            '关于摸鱼鱼',
            '版本信息与开源许可',
            () => aboutMoyu(context),
          ),
        ]),
        const SizedBox(height: 24),
        Center(child: t('摸鱼鱼  ·  工资照旧，快乐另算', 12, color: grey)),
      ],
    );
    final section = report
        ? '今日鉴定书'
        : ['摸鱼鱼', '屏幕用量', '心情日历', '我的', '记一笔'][page];
    final root = page < 4 && !report;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: TweenAnimationBuilder<double>(
                key: ValueKey((page, report)),
                duration: Motion.timing(context),
                curve: Motion.curve,
                tween: Tween(begin: 0, end: 1),
                builder: (_, v, child) => Opacity(
                  opacity: v,
                  child: Transform.translate(
                    offset: Offset(0, 6 * (1 - v)),
                    child: child,
                  ),
                ),
                child: page == 2 && !report
                    ? JournalCalendar(records)
                    : ListView(
                        key: ValueKey((page, report)),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: Layout.page,
                        children: [
                          Row(
                            children: [
                              if (!root)
                                IconButton(
                                  onPressed: () {
                                    if (report) {
                                      change(() => report = false);
                                    } else {
                                      switchPage(0);
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.arrow_back_ios_new_rounded,
                                    size: 20,
                                  ),
                                ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    t(
                                      section,
                                      root ? 26 : 20,
                                      w: FontWeight.w800,
                                    ),
                                    if (root && page == 0)
                                      t(date, 13, color: grey),
                                  ],
                                ),
                              ),
                              if (page == 0 && !report)
                                IconButton(
                                  tooltip: '打卡设置',
                                  onPressed: ready ? configure : null,
                                  icon: const Icon(
                                    Icons.tune_rounded,
                                    color: ink,
                                  ),
                                ),
                              if (page == 0 && !report || page == 4 && !report)
                                IconButton(
                                  tooltip: '评分规则',
                                  onPressed: rules,
                                  icon: const Icon(
                                    Icons.help_outline_rounded,
                                    color: ink,
                                  ),
                                ),
                              if (report)
                                TextButton(
                                  onPressed: () => switchPage(4),
                                  child: const Text('修改记录'),
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          if (!report && page == 0)
                            dashboard()
                          else if (!report && page == 3)
                            personal()
                          else if (screenTimeEnabled && !report && page == 1)
                            UsageHub(
                              day: day,
                              records: records,
                              plan: plan,
                              start: start,
                              end: end,
                              manual: () => switchPage(4),
                            )
                          else if (!report) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 15,
                                vertical: 10,
                              ),
                              decoration: box(mint, 18),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: t(
                                      '已选 ${chosen.length} 项  ·  $score 分',
                                      15,
                                    ),
                                  ),
                                  if (fish > 0)
                                    duration()
                                  else
                                    t('勾选即保存', 13, color: blue),
                                ],
                              ),
                            ),
                            const SizedBox(height: Layout.gap),
                            TextField(
                              controller: search,
                              onChanged: (_) => change(() {}),
                              textInputAction: TextInputAction.search,
                              decoration: InputDecoration(
                                hintText: '搜索 64 项行为和状态',
                                filled: true,
                                fillColor: Colors.white,
                                prefixIcon: const Icon(Icons.search_rounded),
                                suffixIcon: search.text.isEmpty
                                    ? null
                                    : IconButton(
                                        icon: const Icon(Icons.cancel_rounded),
                                        onPressed: () => change(search.clear),
                                      ),
                                border: OutlineInputBorder(
                                  borderSide: BorderSide.none,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                            ),
                            const SizedBox(height: Layout.gap),
                            if (query.isEmpty && common.isNotEmpty) ...[
                              t('常用行为 · 近 30 天', 13, color: grey),
                              const SizedBox(height: 6),
                              SizedBox(
                                height: 46,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: common.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (_, index) {
                                    final i = common[index], a = items[i];
                                    return FilterChip(
                                      label: Text('${a.$1} ${a.$2}'),
                                      selected: chosen.contains(i),
                                      selectedColor: mint,
                                      onSelected: (v) => change(() {
                                        if (a.$3 > 0) actual = null;
                                        if (v) {
                                          chosen.add(i);
                                        } else {
                                          chosen.remove(i);
                                        }
                                        persist();
                                      }),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (query.isNotEmpty)
                              t('全部分类 · ${hits.length} 项匹配', 14, color: grey)
                            else
                              ChoiceBar(
                                '摸鱼行为  $fish',
                                '牛马时刻  $work',
                                busy,
                                (v) => change(() => busy = v),
                              ),
                            const SizedBox(height: Layout.gap),
                            if (busy && query.isEmpty ||
                                query.isNotEmpty &&
                                    hits.any((i) => items[i].$3 == 0))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: pressureCard(pressure),
                              ),
                            if (hits.isEmpty)
                              Center(
                                child: t('没有匹配的行为，换个关键词试试', 15, color: grey),
                              ),
                            GridView.count(
                              physics: const NeverScrollableScrollPhysics(),
                              shrinkWrap: true,
                              crossAxisCount:
                                  MediaQuery.sizeOf(context).width < 360 ||
                                      MediaQuery.textScalerOf(context)
                                              .scale(15) >
                                          18
                                  ? 1
                                  : 2,
                              mainAxisSpacing: Layout.gap,
                              crossAxisSpacing: Layout.gap,
                              mainAxisExtent: 74,
                              children: [for (final i in hits) tile(i)],
                            ),
                          ] else ...[
                            Sea(
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  20,
                                  16,
                                  24,
                                ),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              t(date, 13),
                                              const SizedBox(height: 8),
                                              t(
                                                chosen.isEmpty ? '打工日记' : rank,
                                                24,
                                                w: FontWeight.w900,
                                              ),
                                              const SizedBox(height: 6),
                                              t('摸鱼指数  $score / 100', 15),
                                            ],
                                          ),
                                        ),
                                        SizedBox(
                                          width: 115,
                                          height: 100,
                                          child: FittedBox(child: art),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (sky.isNotEmpty || mood.isNotEmpty)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 8,
                                              ),
                                              child: InkWell(
                                                onTap: note,
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                        vertical: 6,
                                                      ),
                                                  decoration: box(
                                                    Colors.white70,
                                                  ),
                                                  child: t(
                                                    [sky, mood]
                                                        .where(
                                                          (s) => s.isNotEmpty,
                                                        )
                                                        .join("    "),
                                                    14,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ReviewText(
                                            review,
                                            key: ValueKey(day),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: Layout.gap),
                            pressureCard(pressure, full: true),
                            if (trip != null) ...[
                              const SizedBox(height: Layout.gap),
                              tripReport(trip!),
                            ],
                            const SizedBox(height: Layout.gap),
                            clockCard(),
                            const SizedBox(height: 10),
                            wallet(),
                            const SizedBox(height: Layout.gap),
                            if (salary > 0) ...[
                              Container(
                                decoration: box(Colors.white),
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  10,
                                  18,
                                  16,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        t('今日摸鱼购买力', 18, w: FontWeight.w800),
                                        const Spacer(),
                                        duration(),
                                      ],
                                    ),
                                    const Divider(height: 14),
                                    conversion(
                                      '🧋',
                                      '续命奶茶',
                                      '${(amount / 16).toStringAsFixed(1)} 杯',
                                      '按 16 元一杯，少冰不加班',
                                    ),
                                    conversion(
                                      '🍗',
                                      '打工人午饭',
                                      '${(amount / 25).toStringAsFixed(1)} 顿',
                                      '按 25 元一顿，今天敢加鸡腿吗？',
                                    ),
                                    conversion(
                                      '🚇',
                                      '逃离公司',
                                      '${(amount / 4).toStringAsFixed(1)} 趟',
                                      '按 4 元一趟地铁，目的地是家',
                                    ),
                                    conversion(
                                      '🏖️',
                                      '每月攒下的时间',
                                      '${(minutes * days / 60 / hours).toStringAsFixed(1)} 天',
                                      '每天都这样，折合工作日',
                                    ),
                                    const Divider(height: 22),
                                    t(
                                      '按月薪 ÷ 本月周一至周五天数 ÷ 计划净工时估算。各项单独换算，工资照旧，快乐另算。',
                                      12,
                                      color: grey,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: Layout.gap),
                            ],
                            Container(
                              decoration: box(Colors.white),
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      t('今日流水账', 18),
                                      const Spacer(),
                                      t(
                                        '摸鱼 $fish 项 · 忙碌 $work 项',
                                        13,
                                        color: grey,
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 28),
                                  if (chosen.isEmpty)
                                    t('今天没有勾选任何行为', 14, color: grey),
                                  for (final i in chosen)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 5,
                                      ),
                                      child: Row(
                                        children: [
                                          t(
                                            '${items[i].$1}   ${items[i].$2}',
                                            15,
                                          ),
                                          const Spacer(),
                                          t(
                                            items[i].$3 == 0
                                                ? (factors[items[i].$2]!.$2 == 0
                                                      ? '今日好事'
                                                      : '压力 +${factors[items[i].$2]!.$2}')
                                                : '+${items[i].$3} 分',
                                            14,
                                            color: items[i].$3 == 0
                                                ? grey
                                                : blue,
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
            if (root)
              Dock(page, switchPage)
            else
              Padding(
                padding: Layout.footer,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: blue,
                    minimumSize: Layout.action,
                  ),
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    if (!report) {
                      change(() => report = true);
                      return;
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => Poster(
                          date: date,
                          score: score,
                          rank: chosen.isEmpty ? '打工日记' : rank,
                          quote: chosen.isEmpty
                              ? '今天还没勾选行为。'
                              : work >= 3 && fish >= 2
                              ? '忙里偷闲，也是一门时间管理课。'
                              : work >= 3 && fish == 0
                              ? '今天光顾着搬砖，鱼都没等到我。'
                              : minutes >= 60 && fish > 0
                              ? '零碎时间攒一攒，凑出一小时的海边假期。'
                              : quote,
                          city: city,
                          fish: fish,
                          work: work,
                          minutes: minutes,
                          amount: salary > 0 ? money(amount) : null,
                        ),
                      ),
                    );
                  },
                  child: t(
                    report ? '分享鉴定图   ↗' : '生成摸鱼鉴定书   →',
                    17,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
