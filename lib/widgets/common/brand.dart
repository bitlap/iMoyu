import 'package:imoyu/widgets/common/style.dart';
import 'package:material_ui/material_ui.dart';

/// Shared by the in-app artwork and the iOS icon renderer.
class Fish extends CustomPainter {
  const Fish();
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 168, size.height / 140);
    final p = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void fill(Path path, Color color) => c.drawPath(
      path,
      p
        ..style = PaintingStyle.fill
        ..color = color,
    );
    void line(Path path, [double width = 4]) => c.drawPath(
      path,
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = ink,
    );
    void shape(Path path, Color color) {
      fill(path, color);
      line(path);
    }

    void dot(double x, double y, double r, Color color) => c.drawCircle(
      Offset(x, y),
      r,
      p
        ..style = PaintingStyle.fill
        ..color = color,
    );
    const orange = Color(0xffff983f), cream = Color(0xfffff7dd);
    // Split tail and round body.
    shape(
      Path()
        ..moveTo(112, 88)
        ..cubicTo(125, 86, 136, 63, 153, 69)
        ..cubicTo(161, 72, 154, 87, 148, 94)
        ..cubicTo(157, 109, 157, 124, 142, 119)
        ..quadraticBezierTo(131, 117, 110, 101)
        ..close(),
      orange,
    );
    final body = Path()
      ..moveTo(9, 92)
      ..cubicTo(9, 62, 39, 45, 66, 45)
      ..cubicTo(100, 45, 110, 66, 124, 86)
      ..quadraticBezierTo(131, 95, 121, 104)
      ..cubicTo(96, 132, 63, 137, 34, 125)
      ..quadraticBezierTo(9, 116, 9, 92)
      ..close();
    fill(body, orange);
    c.save();
    c.clipPath(body);
    fill(
      Path()
        ..moveTo(0, 97)
        ..cubicTo(45, 82, 64, 129, 125, 100)
        ..lineTo(124, 141)
        ..lineTo(0, 141)
        ..close(),
      cream,
    );
    c.restore();
    line(body);
    // Closed eye, rosy cheek, smile, fin.
    line(
      Path()
        ..moveTo(36, 82)
        ..quadraticBezierTo(44, 93, 53, 81),
      5,
    );
    line(
      Path()
        ..moveTo(17, 94)
        ..quadraticBezierTo(22, 104, 30, 94),
      3.6,
    );
    fill(
      Path()..addOval(const Rect.fromLTWH(48, 91, 16, 9)),
      const Color(0xffff6a49),
    );
    shape(
      Path()
        ..moveTo(80, 95)
        ..cubicTo(85, 81, 106, 76, 103, 89)
        ..cubicTo(100, 103, 88, 108, 80, 101),
      const Color(0xffffc457),
    );
    // Hand resting on the forehead, with a jade cuff.
    shape(
      Path()
        ..moveTo(130, 27)
        ..lineTo(112, 22)
        ..cubicTo(90, 9, 78, 7, 57, 13)
        ..lineTo(35, 21)
        ..cubicTo(27, 24, 27, 30, 31, 34)
        ..cubicTo(19, 38, 22, 50, 32, 50)
        ..quadraticBezierTo(54, 43, 67, 46)
        ..lineTo(53, 51)
        ..cubicTo(41, 56, 47, 69, 59, 65)
        ..lineTo(76, 60)
        ..cubicTo(95, 62, 103, 57, 112, 52)
        ..lineTo(124, 56)
        ..close(),
      Colors.white,
    );
    line(
      Path()
        ..moveTo(31, 34)
        ..quadraticBezierTo(45, 28, 58, 26),
      3,
    );
    line(
      Path()
        ..moveTo(67, 46)
        ..quadraticBezierTo(76, 41, 83, 43),
      3,
    );
    shape(
      Path()
        ..moveTo(119, 21)
        ..quadraticBezierTo(120, 16, 126, 18)
        ..lineTo(147, 25)
        ..quadraticBezierTo(153, 27, 151, 34)
        ..lineTo(143, 57)
        ..quadraticBezierTo(142, 62, 136, 61)
        ..lineTo(115, 54)
        ..quadraticBezierTo(108, 52, 111, 45)
        ..close(),
      blue,
    );
    dot(124, 44, 3.5, mint);
    // Little pat marks.
    line(
      Path()
        ..moveTo(9, 42)
        ..lineTo(13, 49)
        ..moveTo(6, 59)
        ..lineTo(12, 60),
      3.6,
    );
    c.restore();
  }

  @override
  bool shouldRepaint(Fish oldDelegate) => false;
}
