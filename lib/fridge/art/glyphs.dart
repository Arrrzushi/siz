import 'package:flutter/widgets.dart';

import '../../theme/look.dart';
import 'vector_art.dart';

/// Small line icons on a 24 grid, drawn with the same round pen as the rest.
enum Glyph {
  fridge('M7 3L17 3Q19 3 19 5L19 19Q19 21 17 21L7 21Q5 21 5 19L5 5Q5 3 7 3ZM5 10L19 10M15.5 6L15.5 7.5M15.5 13L15.5 16.5'),
  list('M9 6L20 6M9 12L20 12M9 18L20 18M4.5 6L4.6 6M4.5 12L4.6 12M4.5 18L4.6 18'),
  plus('M12 5L12 19M5 12L19 12'),
  settle('M4 8.5L18.5 8.5M15 5L18.5 8.5L15 12M20 15.5L5.5 15.5M9 12L5.5 15.5L9 19'),
  flat('M3.5 11.5L12 4L20.5 11.5M6 9.5L6 20L18 20L18 9.5M10 20L10 14L14 14L14 20'),
  close('M6 6L18 18M18 6L6 18'),
  back('M14.5 5L8 12L14.5 19'),
  next('M9.5 5L16 12L9.5 19'),
  check('M5 12.5L10 17.5L19.5 7'),
  copy('M9 9L19 9L19 20L9 20ZM15 9L15 4L5 4L5 15L9 15'),
  scan('M4 8.5L4 4L8.5 4M15.5 4L20 4L20 8.5M20 15.5L20 20L15.5 20M8.5 20L4 20L4 15.5M7.5 12L16.5 12'),
  search('M17 10.5C17 14 14.1 17 10.5 17C6.9 17 4 14.1 4 10.5C4 6.9 6.9 4 10.5 4C14.1 4 17 6.9 17 10.5ZM15.5 15.5L20 20'),
  trash('M4.5 7L19.5 7M9.5 7L9.5 4L14.5 4L14.5 7M6.5 7L7.5 20L16.5 20L17.5 7M10.5 11L10.7 16M13.5 11L13.3 16'),
  pencil('M5 19L6 15L16 5L19 8L9 18ZM14 7L17 10'),
  minus('M6 12L18 12'),
  calendar('M5 6L19 6L19 20L5 20ZM5 10.5L19 10.5M9 3.5L9 7.5M15 3.5L15 7.5'),
  phone('M8 3L16 3Q18 3 18 5L18 19Q18 21 16 21L8 21Q6 21 6 19L6 5Q6 3 8 3ZM11 17.7L13 17.7'),
  bag('M5 9L19 9L17.8 20L6.2 20ZM9 12L9 7.5Q9 4 12 4Q15 4 15 7.5L15 12'),
  receipt('M6 3.5L8 5L10 3.5L12 5L14 3.5L16 5L18 3.5L18 20.5L16 19L14 20.5L12 19L10 20.5L8 19L6 20.5ZM9 9.5L15 9.5M9 13.5L15 13.5'),
  alert('M12 4L21 20L3 20ZM12 10L12 14.4M12 17.3L12.1 17.3'),
  camera('M4 8L8 8L9.6 5.4L14.4 5.4L16 8L20 8L20 19L4 19ZM15.4 13.2C15.4 15 13.9 16.6 12 16.6C10.1 16.6 8.6 15 8.6 13.2C8.6 11.3 10.1 9.8 12 9.8C13.9 9.8 15.4 11.3 15.4 13.2Z'),
  photo('M4 5L20 5L20 19L4 19ZM4.5 17L9 12L12 15L15 11.5L19.5 16.5M9 8.8L9.1 8.8'),
  note('M5 4L19 4L19 14L14 19L5 19ZM19 14L14 14L14 19M8.5 8.5L15.5 8.5M8.5 12L12 12'),
  sticker('M12 3.5C16.7 3.5 20.5 7.3 20.5 12C20.5 12.6 20.4 13.2 20.3 13.8L13.8 20.3C13.2 20.4 12.6 20.5 12 20.5C7.3 20.5 3.5 16.7 3.5 12C3.5 7.3 7.3 3.5 12 3.5ZM20.3 13.8C16 13 13 16 13.8 20.3M9 10L9.1 10M14.5 10L14.6 10'),
  share('M12 14L12 4M8 7.6L12 3.6L16 7.6M6.5 11L5 11L5 20.5L19 20.5L19 11L17.5 11'),
  sound('M4.5 9.5L8 9.5L12.5 5.5L12.5 18.5L8 14.5L4.5 14.5ZM15.8 9.5Q17.4 12 15.8 14.5M18.6 7Q21.6 12 18.6 17'),
  repeat('M5 11Q5 6.5 9.5 6.5L18 6.5M15 3.5L18 6.5L15 9.5M19 13Q19 17.5 14.5 17.5L6 17.5M9 14.5L6 17.5L9 20.5'),
  undo('M9 6L4.5 10.5L9 15M5 10.5L14 10.5Q19.5 10.5 19.5 15Q19.5 19 15 19L11 19');

  const Glyph(this.d);
  final String d;
}

class GlyphIcon extends StatelessWidget {
  const GlyphIcon(this.glyph, {super.key, this.size = 24, this.color = ink});
  final Glyph glyph;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GlyphPainter(glyph, color));
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color);
  final Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => paintGlyph(canvas, glyph, size.width, color);

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}

void paintGlyph(Canvas canvas, Glyph glyph, double size, Color color) {
  canvas.save();
  canvas.scale(size / 24);
  canvas.drawPath(
    svgPath(glyph.d),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );
  canvas.restore();
}
