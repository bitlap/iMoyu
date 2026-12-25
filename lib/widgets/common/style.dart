import 'package:imoyu/config/features.dart';
import 'package:material_ui/material_ui.dart';

const ink = Color(0xff173b38),
    blue = Color(0xff087b68),
    skyBlue = Color(0xffc9eee0),
    paper = Color(0xfff3f6f3),
    grey = Color(0xff627670);
const apricot = Color(0xffffdb8b),
    mint = Color(0xffddf3e9),
    coral = Color(0xffbc5129);
const track = Color(0xffe4ece8),
    mutedLine = Color(0xffcbdad5),
    disabledInk = Color(0xff9fafa9),
    warningInk = Color(0xff92540c),
    danger = Color(0xffaf352b),
    honey = Color(0xffffedc8);
const pressureColors = [
  Color(0xffed8952),
  Color(0xffe7b348),
  Color(0xff50b29e),
  blue,
];

abstract final class Layout {
  static const edge = 20.0, card = 16.0, gap = 12.0, small = 8.0, radius = 20.0;
  static const action = Size.fromHeight(52);
  static const footer = EdgeInsets.fromLTRB(edge, 8, edge, 8);
  static const inset = EdgeInsets.all(card);
  static const page = EdgeInsets.fromLTRB(edge, 8, edge, 24);
}

abstract final class Motion {
  static const curve = Curves.easeOutCubic;
  static Duration timing(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 180);
}

const actionText = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w600,
  height: 1.3,
);
const titleText = TextStyle(
  fontSize: 20,
  fontWeight: FontWeight.w700,
  color: ink,
);
Widget heading(String s) => Padding(
  padding: const EdgeInsets.only(top: 20, bottom: 12),
  child: t(s, 17, w: FontWeight.w700),
);

class ChoiceBar extends StatelessWidget {
  const ChoiceBar(
    this.first,
    this.second,
    this.selected,
    this.select, {
    super.key,
  });
  final String first, second;
  final bool selected;
  final ValueChanged<bool>? select;
  @override
  Widget build(BuildContext context) => Container(
    decoration: box(track, 16),
    padding: const EdgeInsets.all(4),
    child: Stack(
      children: [
        Positioned.fill(
          child: AnimatedAlign(
            duration: Motion.timing(context),
            curve: Motion.curve,
            alignment: selected ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: .5,
              heightFactor: 1,
              child: DecoratedBox(decoration: box(Colors.white, 12)),
            ),
          ),
        ),
        Row(
          children: [
            for (final b in [false, true])
              Expanded(
                child: Semantics(
                  selected: selected == b,
                  button: true,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: select == null ? null : () => select!(b),
                      child: Container(
                        alignment: Alignment.center,
                        constraints: const BoxConstraints(minHeight: 40),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: t(
                          b ? second : first,
                          15,
                          color: b == selected ? blue : grey,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

ThemeData moyuTheme() => ThemeData(
  scaffoldBackgroundColor: paper,
  useMaterial3: true,
  fontFamilyFallback: const ['PingFang SC', 'Helvetica Neue'],
  textTheme: const TextTheme(
    titleLarge: titleText,
    titleMedium: TextStyle(
      fontWeight: FontWeight.w600,
      fontSize: 16,
      color: ink,
    ),
    bodyLarge: TextStyle(fontSize: 16, height: 1.38, color: ink),
    bodyMedium: TextStyle(fontSize: 15, height: 1.38, color: ink),
    bodySmall: TextStyle(fontSize: 13, height: 1.38, color: grey),
    labelLarge: actionText,
  ),
  highlightColor: blue.withValues(alpha: .08),
  focusColor: blue.withValues(alpha: .10),
  hoverColor: blue.withValues(alpha: .04),
  snackBarTheme: const SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    backgroundColor: ink,
    actionTextColor: mint,
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: blue,
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    ),
  ),
  progressIndicatorTheme: const ProgressIndicatorThemeData(color: blue),

  colorScheme: ColorScheme.fromSeed(
    seedColor: blue,
    primary: blue,
    surface: Colors.white,
    onSurface: ink,
    onSurfaceVariant: grey,
    primaryContainer: mint,
    onPrimaryContainer: ink,
    secondary: blue,
    secondaryContainer: mint,
    onSecondaryContainer: ink,
    error: danger,
    outline: grey,
  ),
  splashFactory: NoSplash.splashFactory,
  appBarTheme: const AppBarTheme(
    backgroundColor: paper,
    foregroundColor: ink,
    titleTextStyle: titleText,
    elevation: 0,
    scrolledUnderElevation: 0,
    surfaceTintColor: Colors.transparent,
    centerTitle: true,
  ),
  dividerTheme: const DividerThemeData(color: Color(0xffe3ebe7), thickness: 1),
  bottomSheetTheme: const BottomSheetThemeData(
    backgroundColor: Colors.white,
    showDragHandle: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      textStyle: actionText,
      backgroundColor: blue,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      textStyle: actionText,
      foregroundColor: blue,
      side: const BorderSide(color: Color(0xffa1c8bd)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  ),
  inputDecorationTheme: const InputDecorationTheme(
    filled: true,
    fillColor: paper,
    floatingLabelStyle: TextStyle(color: blue, fontWeight: FontWeight.w600),
  ),
);
Widget t(String s, double size, {Color color = ink, FontWeight? w}) => Text(
  s,
  style: TextStyle(
    color: color,
    fontSize: size,
    fontWeight: w ?? (size <= 13 ? FontWeight.w500 : FontWeight.w600),
    height: size <= 15 ? 1.38 : 1.26,
    fontFeatures: const [FontFeature.tabularFigures()],
  ),
);
BoxDecoration box(Color c, [double r = Layout.radius]) =>
    BoxDecoration(color: c, borderRadius: BorderRadius.circular(r));

class Sea extends StatelessWidget {
  final Widget child;
  const Sea({required this.child, super.key});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xffdef7e7), Color(0xff9fdfce)],
        ),
      ),
      child: CustomPaint(painter: _SeaArt(), child: child),
    ),
  );
}

class _SeaArt extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint();
    double w = s.width, h = s.height;
    c.drawCircle(
      Offset(w * .81, h * .39),
      w * .146,
      p..color = const Color(0xffffedb1),
    );
    for (final (i, color) in const [
      0x54ffffff,
      0x5424a68a,
      0x55279991,
    ].indexed) {
      final y = h * (.73 + i * .09);
      c.drawPath(
        Path()
          ..moveTo(0, y)
          ..cubicTo(w * .36, y + 45, w * .58, y - 62, w, y - 16)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        p..color = Color(color),
      );
    }
    for (final a in const [
      Offset(.53, .32),
      Offset(.95, .2),
      Offset(.46, .65),
      Offset(.6, .12),
    ]) {
      final point = Offset(w * a.dx, h * a.dy);
      c.drawCircle(point, 4, p..color = Colors.white70);
    }
  }

  @override
  bool shouldRepaint(_SeaArt old) => false;
}

Widget tileRow(
  IconData icon,
  String title,
  String subtitle,
  VoidCallback action, {
  Color color = blue,
}) => Material(
  color: Colors.transparent,
  child: InkWell(
    onTap: action,
    borderRadius: BorderRadius.circular(14),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: box(color.withValues(alpha: .1), 12),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                t(title, 15),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  t(subtitle, 12, color: grey, w: FontWeight.w500),
                ],
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: grey, size: 20),
        ],
      ),
    ),
  ),
);
Widget groupCard(List<Widget> lines) => Container(
  decoration: box(Colors.white),
  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
  child: Column(
    children: [
      for (final (i, line) in lines.indexed) ...[
        if (i > 0) const Divider(height: 1, indent: 50),
        line,
      ],
    ],
  ),
);

class Dock extends StatelessWidget {
  final int index;
  final ValueChanged<int> change;
  const Dock(this.index, this.change, {super.key});
  @override
  Widget build(BuildContext context) {
    const icons = [
      Icons.home_rounded,
      Icons.bar_chart_rounded,
      Icons.calendar_month_rounded,
      Icons.person_rounded,
    ];
    const labels = ['今日', '用量', '日历', '我的'];
    const shadow = [
      BoxShadow(color: Color(0x1217493d), blurRadius: 18, offset: Offset(0, 5)),
    ];
    return Padding(
      padding: Layout.footer,
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 64,
              decoration: box(Colors.white, 34).copyWith(boxShadow: shadow),
              padding: const EdgeInsets.all(5),
              child: Row(
                children: [
                  for (final i in const [0, if (screenTimeEnabled) 1, 2, 3])
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: index == i,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => change(i),
                          child: AnimatedContainer(
                            duration: Motion.timing(context),
                            curve: Motion.curve,
                            decoration: box(
                              index == i ? mint : Colors.transparent,
                              28,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  icons[i],
                                  size: 23,
                                  color: index == i ? blue : grey,
                                ),
                                t(
                                  labels[i],
                                  11,
                                  color: index == i ? blue : grey,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 60,
            height: 60,
            decoration: box(blue, 32).copyWith(boxShadow: shadow),
            child: IconButton(
              tooltip: '记一笔',
              onPressed: () => change(4),
              icon: const Icon(
                Icons.add_rounded,
                size: 33,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
