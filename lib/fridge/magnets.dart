import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../theme/look.dart';
import 'art/cat_art.dart';
import 'art/vector_art.dart';
import 'paper.dart';

TextPainter layText(
  String text,
  TextStyle style, {
  double max = double.infinity,
  int lines = 1,
  TextAlign align = TextAlign.left,
}) => TextPainter(
  text: TextSpan(text: text, style: style),
  textDirection: TextDirection.ltr,
  maxLines: lines,
  ellipsis: '…',
  textAlign: align,
)..layout(maxWidth: max);

/// [style], made smaller if [text] would not fit in [max] on one line. People
/// write smaller when they run out of paper; they do not trail off in dots.
TextStyle shrinkToFit(String text, TextStyle style, double max, {double least = .6}) {
  final wide = layText(text, style).width;
  if (wide <= max) return style;
  return style.copyWith(
    fontSize: style.fontSize! * (max / wide * .985).clamp(least, 1.0),
  );
}

/// Round plastic button with someone's initial. Whoever paid a bill, their
/// magnet holds it up.
void paintButtonMagnet(
  Canvas canvas,
  Offset c,
  double r,
  Plastic p,
  String initial, {
  bool shadow = true,
}) {
  if (shadow) {
    canvas.drawCircle(
      c + Offset(r * .12, r * .34),
      r,
      Paint()
        ..color = const Color(0x59161A3C)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .22),
    );
  }
  canvas.drawCircle(c + Offset(0, r * .16), r, Paint()..color = p.side);
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..shader = ui.Gradient.radial(
        c + Offset(-r * .3, -r * .45),
        r * 1.7,
        [Color.lerp(p.face, const Color(0xFFFFFFFF), .22)!, p.face, p.face],
        [0, .55, 1],
      ),
  );
  // The moulded dish in the middle.
  canvas.drawCircle(
    c,
    r * .76,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .07
      ..shader = ui.Gradient.linear(
        c - Offset(0, r * .76),
        c + Offset(0, r * .76),
        [p.side.withValues(alpha: .6), const Color(0x66FFFFFF)],
      ),
  );
  final t = layText(
    initial,
    TextStyle(
      fontFamily: 'Bagel',
      fontFamilyFallback: devanagari,
      fontSize: r * 1.12,
      color: p.mark,
      height: 1,
    ),
  );
  t.paint(canvas, c - Offset(t.width / 2, t.height / 2));
  canvas.drawArc(
    Rect.fromCircle(center: c, radius: r * .87),
    -2.5,
    1.0,
    false,
    Paint()
      ..color = const Color(0xB3FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .1
      ..strokeCap = StrokeCap.round,
  );
}

/// One chunky alphabet magnet, the kind that comes in a bag of sixty.
class LetterMagnet {
  LetterMagnet(this.letter, this.plastic, this.fontSize) {
    _text = layText(letter, _style(plastic.face));
  }
  final String letter;
  final Plastic plastic;
  final double fontSize;
  late final TextPainter _text;

  TextStyle _style(Color c) => TextStyle(
    fontFamily: 'Bagel',
    fontFamilyFallback: devanagari,
    fontSize: fontSize,
    height: 1,
    color: c,
  );

  double get depth => fontSize * .075;
  Size get size => Size(_text.width + 4, fontSize * 1.02 + depth);

  Baked bake(double scale) => Baked.draw(size, scale, (c) {
    const at = Offset(2, 0);
    void glyph(Offset o, Color color, {Paint? paint}) {
      layText(
        letter,
        paint == null
            ? _style(color)
            : TextStyle(
                fontFamily: 'Bagel',
                fontFamilyFallback: devanagari,
                fontSize: fontSize,
                height: 1,
                foreground: paint,
              ),
      ).paint(c, at + o);
    }

    for (var d = depth; d > 0; d -= .5) {
      glyph(Offset(0, d), plastic.side);
    }
    final box = Offset.zero & size;
    glyph(
      Offset.zero,
      plastic.face,
      paint: Paint()
        ..shader = ui.Gradient.linear(
          box.topLeft,
          box.bottomLeft,
          [
            Color.lerp(plastic.face, const Color(0xFFFFFFFF), .16)!,
            plastic.face,
            Color.lerp(plastic.face, plastic.side, .18)!,
          ],
          [0, .5, 1],
        ),
    );
    // A bevel: the letter minus itself nudged down and right leaves a thin
    // rim of light along the top left edges.
    c.saveLayer(box.inflate(4), Paint());
    glyph(const Offset(.2, .3), const Color(0xB8FFFFFF));
    c.saveLayer(box.inflate(4), Paint()..blendMode = BlendMode.dstOut);
    glyph(Offset(fontSize * .03, fontSize * .045), const Color(0xFF000000));
    c.restore();
    c.restore();
  });
}

/// Soft shadow of any sprite, baked once from its silhouette.
Baked bakeShadow(Baked source, double scale) {
  const room = 14.0;
  final size = Size(source.size.width + room * 2, source.size.height + room * 2);
  return Baked.draw(size, math.min(scale, 1.5), (c) {
    c.saveLayer(
      null,
      Paint()
        ..imageFilter = ui.ImageFilter.blur(sigmaX: 3.2, sigmaY: 3.2)
        ..colorFilter = const ColorFilter.mode(
          Color(0x6B161A3C),
          BlendMode.srcIn,
        ),
    );
    c.translate(room, room);
    source.paintFlat(c);
    c.restore();
  });
}

const double shadowRoom = 14;

const Size choreSize = Size(108, 98);
const double choreArt = 58;

/// A chore: die-cut drawing on a rubber magnet with a name strip. [done]
/// draws the other side.
Baked bakeChore(
  Art art, {
  required String name,
  required String who,
  required String when,
  required bool late,
  required Plastic plastic,
  required String initial,
  required bool done,
  required double scale,
}) => Baked.draw(choreSize, scale, (c) {
  final left = (choreSize.width - choreArt) / 2;
  const k = choreArt / Art.grid;
  c.save();
  c.translate(left, 4);
  if (done) {
    // The back is a mirror image, in bare magnet.
    c.translate(choreArt, 0);
    c.scale(-k, k);
  } else {
    c.scale(k);
  }
  c.save();
  c.translate(0, 3.4);
  art.paintSilhouette(c, done ? const Color(0xFF1B1D28) : const Color(0xFF9BA3B7), by: 4.4);
  c.restore();
  art.paintSilhouette(c, done ? const Color(0xFF3B3E4E) : const Color(0xFFFFFFFF), by: 4.4);
  if (!done) art.paint(c);
  c.restore();

  if (done) {
    final mid = Offset(choreSize.width / 2, 4 + choreArt * .56);
    c.drawCircle(mid, 18, Paint()..color = paper);
    c.drawPath(
      Path()
        ..moveTo(mid.dx - 9, mid.dy + 1)
        ..lineTo(mid.dx - 2.5, mid.dy + 8)
        ..lineTo(mid.dx + 11, mid.dy - 9),
      Paint()
        ..color = biro
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  // Name strip, stuck across the bottom of the magnet.
  final title = layText(
    name,
    Type.strong.copyWith(fontSize: 13, height: 1.15),
    max: choreSize.width - 10,
  );
  final sub = layText(
    done ? '$who did it' : '$who, $when',
    Type.small.copyWith(
      fontSize: 11.5,
      height: 1.15,
      color: late && !done ? oweRed : inkSoft,
      fontWeight: late && !done ? FontWeight.w700 : FontWeight.w600,
    ),
    max: choreSize.width - 10,
  );
  final w = math.max(title.width, sub.width) + 10;
  final strip = RRect.fromRectAndRadius(
    Rect.fromCenter(
      center: Offset(choreSize.width / 2, 79),
      width: w,
      height: title.height + sub.height + 5,
    ),
    const Radius.circular(5),
  );
  c.drawRRect(strip.shift(const Offset(0, 1.6)), Paint()..color = const Color(0xFF9BA3B7));
  c.drawRRect(strip, Paint()..color = const Color(0xFFFFFFFF));
  title.paint(c, Offset((choreSize.width - title.width) / 2, strip.top + 2.5));
  sub.paint(
    c,
    Offset((choreSize.width - sub.width) / 2, strip.top + 2.5 + title.height),
  );
  if (!done) {
    paintButtonMagnet(
      c,
      Offset(left + choreArt + 2, 13),
      10.5,
      plastic,
      initial,
      shadow: false,
    );
  }
});

/// The cat, on a thick round magnet.
void paintCatMagnet(Canvas c, Offset centre, double r) {
  c.drawCircle(
    centre + Offset(r * .08, r * .22),
    r,
    Paint()
      ..color = const Color(0x52161A3C)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .16),
  );
  c.drawCircle(centre + Offset(0, r * .09), r, Paint()..color = const Color(0xFFC98D97));
  c.drawCircle(centre, r, Paint()..color = const Color(0xFFFFFFFF));
  c.save();
  final d = r * 1.86;
  c.translate(centre.dx - d / 2, centre.dy - d / 2);
  const CatDiscPainter().paint(c, Size(d, d));
  c.restore();
  c.drawArc(
    Rect.fromCircle(center: centre, radius: r * .93),
    -2.5,
    .9,
    false,
    Paint()
      ..color = const Color(0xCCFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .05
      ..strokeCap = StrokeCap.round,
  );
}

const Size noteSize = Size(148, 138);
const Offset notePin = Offset(74, 20);

/// A page off a spiral pad with the running total written on it in biro.
Baked bakeNote({
  required String headline,
  required String amount,
  required List<String> lines,
  required double scale,
}) => Baked.draw(noteSize, scale, (c) {
  final w = noteSize.width, h = noteSize.height;
  final path = Path()..moveTo(0, 6);
  // Torn-off spiral holes along the top.
  for (var x = 8.0; x < w - 4; x += 10) {
    path
      ..lineTo(x - 2.6, 6)
      ..arcToPoint(Offset(x + 2.6, 6), radius: const Radius.circular(2.9), clockwise: false);
  }
  path
    ..lineTo(w, 6)
    ..lineTo(w, h - 2)
    ..lineTo(0, h)
    ..close();
  c.drawPath(path, Paint()..color = const Color(0xFFF7FAFF));
  c.save();
  c.clipPath(path);
  final rule = Paint()
    ..color = const Color(0x4D7FA6DE)
    ..strokeWidth = 1;
  for (var y = 68.0; y < h; y += 19) {
    c.drawLine(Offset(0, y), Offset(w, y), rule);
  }
  final head = layText(headline, Type.hand.copyWith(fontSize: 16, height: 1), max: w - 20);
  head.paint(c, Offset((w - head.width) / 2, 53));
  final big = layText(
    amount,
    shrinkToFit(
      amount,
      Type.hand.copyWith(fontSize: 25, height: 1, fontWeight: FontWeight.w700),
      w - 16,
    ),
    max: w - 16,
  );
  final bx = (w - big.width) / 2;
  big.paint(c, Offset(bx, 70));
  // Underlined twice, the way you do when you mean it.
  final pen = Paint()
    ..color = biro
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.7
    ..strokeCap = StrokeCap.round;
  c.drawPath(
    Path()
      ..moveTo(bx, 100)
      ..quadraticBezierTo(w / 2, 96.5, bx + big.width, 98.5)
      ..moveTo(bx + 8, 103.5)
      ..quadraticBezierTo(w / 2, 100.5, bx + big.width - 6, 102),
    pen,
  );
  var y = 108.0;
  for (final l in lines.take(1)) {
    final t = layText(
      l,
      shrinkToFit(l, Type.hand.copyWith(fontSize: 14, height: 1), w - 14, least: .75),
      max: w - 14,
    );
    t.paint(c, Offset((w - t.width) / 2, y));
    y += 16;
  }
  c.restore();
});

const Size clipSize = Size(104, 116);
const Offset clipPin = Offset(52, 16);

/// Bulldog clip holding the bills that do not fit on the door.
Baked bakeClip({required int count, required double scale}) =>
    Baked.draw(clipSize, scale, (c) {
      final w = clipSize.width;
      void sheet(double turn, Offset shift, Color color) {
        c.save();
        c.translate(w / 2 + shift.dx, 30 + shift.dy);
        c.rotate(turn);
        final r = Rect.fromLTWH(-36, -8, 72, 84);
        c.drawRect(r.shift(const Offset(.8, 1.4)), Paint()..color = const Color(0x33161A3C));
        c.drawRect(r, Paint()..color = color);
        c.restore();
      }

      sheet(.1, const Offset(3, 0), const Color(0xFFE9E9E4));
      sheet(-.085, const Offset(-3, 0), const Color(0xFFF1F1EC));
      sheet(.02, Offset.zero, paper);
      final n = layText('$count', Type.till.copyWith(fontSize: 38));
      n.paint(c, Offset((w - n.width) / 2, 46));
      final t = layText(
        count == 1 ? 'more bill' : 'more bills',
        Type.till.copyWith(fontSize: 16),
      );
      t.paint(c, Offset((w - t.width) / 2, 82));

      final body = Path()
        ..moveTo(12, 34)
        ..lineTo(19, 15)
        ..quadraticBezierTo(21, 11, 26, 11)
        ..lineTo(w - 26, 11)
        ..quadraticBezierTo(w - 21, 11, w - 19, 15)
        ..lineTo(w - 12, 34)
        ..close();
      c.drawPath(
        body.shift(const Offset(0, 2)),
        Paint()
          ..color = const Color(0x66161A3C)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
      c.drawPath(
        body,
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(0, 10),
            const Offset(0, 34),
            chromeColors,
            chromeStops,
          ),
      );
      c.drawRRect(
        RRect.fromLTRBR(10, 31, w - 10, 37, const Radius.circular(3)),
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(0, 31),
            const Offset(0, 37),
            const [Color(0xFFF7F9FB), Color(0xFF8C97A6)],
          ),
      );
      c.drawCircle(Offset(w / 2, 22), 4.2, Paint()..color = const Color(0xFF667084));
      c.drawCircle(Offset(w / 2, 21.4), 3, Paint()..color = const Color(0xFFDDE3EA));
    });

/// Chrome is a picture of the kitchen: pale ceiling, a dark horizon, then the
/// floor coming back up bright.
const List<Color> chromeColors = [
  Color(0xFFDCE3EA),
  Color(0xFFFFFFFF),
  Color(0xFFB9C4D0),
  Color(0xFF5C6879),
  Color(0xFFA9B4C2),
  Color(0xFFF3F6F9),
  Color(0xFF98A3B2),
];
const List<double> chromeStops = [0, .18, .4, .52, .62, .84, 1];

const Size tagSize = Size(72, 74);
const Offset tagPin = Offset(46, 4);

/// Paper tag tied to the handle: what is behind the door.
Baked bakeTag({required int toBuy, required double scale}) =>
    Baked.draw(tagSize, scale, (c) {
      const top = 22.0;
      final string = Paint()
        ..color = const Color(0xFFC23A26)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;
      c.drawPath(
        Path()
          ..moveTo(tagPin.dx - 3, 0)
          ..quadraticBezierTo(30, 14, 36, top + 7)
          ..moveTo(tagPin.dx + 4, 0)
          ..quadraticBezierTo(46, 16, 36, top + 7),
        string,
      );
      final w = tagSize.width - 4;
      final path = Path()
        ..moveTo(14, top)
        ..lineTo(w - 10, top)
        ..lineTo(w, top + 11)
        ..lineTo(w, tagSize.height - 3)
        ..lineTo(4, tagSize.height - 3)
        ..lineTo(4, top + 11)
        ..close();
      c.drawPath(path.shift(const Offset(0, 1.4)), Paint()..color = const Color(0xFFB7974F));
      c.drawPath(path, Paint()..color = const Color(0xFFFFF0C4));
      c.drawCircle(const Offset(36, top + 7), 3.6, Paint()..color = const Color(0xFFC23A26));
      c.drawCircle(const Offset(36, top + 7), 1.8, Paint()..color = const Color(0xFF7A1F12));
      final a = layText('Shopping', Type.strong.copyWith(fontSize: 13, height: 1), max: w - 8);
      final b = layText(
        toBuy == 0 ? 'all bought' : '$toBuy to buy',
        Type.hand.copyWith(fontSize: 14, height: 1),
        max: w - 6,
      );
      a.paint(c, Offset((w + 4 - a.width) / 2, top + 15));
      b.paint(c, Offset((w + 4 - b.width) / 2, top + 31));
    });
