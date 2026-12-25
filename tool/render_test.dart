import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:imoyu/widgets/common/brand.dart';

void main() {
  test('export logo', () async {
    for (final icon in [true, false]) {
      final r = PictureRecorder();
      final c = Canvas(r)..scale(6.4);
      if (icon) {
        c.drawColor(const Color(0xffbceedd), BlendMode.src);
        c.translate(10, 21.66667);
      }
      const Fish().paint(
        c,
        icon ? const Size(140, 116.66667) : const Size(168, 140),
      );
      final img = await r.endRecording().toImage(
        icon ? 1024 : 1076,
        icon ? 1024 : 896,
      );
      File(icon ? 'brand.png' : 'logo.png').writeAsBytesSync(
        (await img.toByteData(format: ImageByteFormat.png))!.buffer
            .asUint8List(),
      );
    }
  });
}
