import 'package:flutter/widgets.dart';
import 'package:qr/qr.dart';

import '../theme/look.dart';

/// A QR code in biro ink. The quiet border is part of the standard.
class QrView extends StatelessWidget {
  const QrView(this.data, {super.key, required this.label, this.size = 200});
  final String data;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: label,
    child: CustomPaint(size: Size.square(size), painter: _QrPainter(data)),
  );
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.data)
    : _image = QrImage(
        QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M),
      );
  final String data;
  final QrImage _image;

  @override
  void paint(Canvas canvas, Size size) {
    const quiet = 4;
    final n = _image.moduleCount;
    final cell = size.width / (n + quiet * 2);
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFFFFF));
    final path = Path();
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (_image.isDark(r, c)) {
          path.addRect(
            Rect.fromLTWH((c + quiet) * cell, (r + quiet) * cell, cell + .3, cell + .3),
          );
        }
      }
    }
    canvas.drawPath(path, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.data != data;
}
