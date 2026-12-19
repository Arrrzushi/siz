import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../theme/look.dart';
import 'magnets.dart';
import 'paper.dart';

const Size stickySize = Size(116, 114);
const Offset stickyPin = Offset(58, 9);

/// A sticky note in somebody's handwriting.
Baked bakeSticky({
  required String text,
  required String? to,
  required String from,
  required int paperTint,
  required double scale,
}) => Baked.draw(stickySize, scale, (c) {
  final w = stickySize.width, h = stickySize.height;
  final (_, face, glue) = notePapers[paperTint % notePapers.length];
  final sheet = Offset.zero & stickySize;
  c.drawRect(sheet, Paint()..color = face);
  c.drawRect(
    sheet,
    Paint()
      ..shader = ui.Gradient.linear(Offset.zero, Offset(0, h), [
        glue,
        face.withValues(alpha: 0),
        Color.lerp(face, const Color(0xFFFFFFFF), .45)!,
      ], const [0, .24, 1]),
  );
  var y = 12.0;
  if (to != null) {
    final t = layText('$to,', Type.hand.copyWith(fontSize: 14, height: 1.15), max: w - 16);
    t.paint(c, Offset(9, y));
    y += t.height + 1;
  }
  final by = layText(
    from,
    Type.hand.copyWith(fontSize: 13, height: 1.1, color: const Color(0xFF4A5180)),
    max: w - 18,
  );
  final room = h - y - by.height - 7;
  // Write big if there is room for it, smaller if there is a lot to say.
  late TextPainter body;
  for (final size in const [21.0, 18.0, 16.0, 14.0, 12.5, 11.0]) {
    final style = Type.hand.copyWith(fontSize: size, height: 1.16);
    body = layText(text, style, max: w - 17, lines: math.max(1, (room / (size * 1.16)).floor()));
    final longest = text
        .split(RegExp(r'\s+'))
        .fold(0.0, (m, word) => math.max(m, layText(word, style).width));
    if (!body.didExceedMaxLines && body.height <= room && longest <= w - 17) break;
  }
  body.paint(c, Offset(9, y + math.max(0, (room - body.height) / 2.6)));
  by.paint(c, Offset(w - by.width - 9, h - by.height - 5));
});

/// Room for the picture and a white border, with a wider one to write on.
Size printSize(int width, int height) {
  final shape = (width / math.max(1, height)).clamp(.62, 1.6);
  final w = shape >= 1 ? 134.0 : 104.0;
  return Size(w + 14, w / shape + 34);
}

Baked bakePrint(ui.Image? image, {required Size size, required String caption, required double scale}) =>
    Baked.draw(size, scale, (c) => paintPrint(c, size, image, caption));

void paintPrint(Canvas c, Size size, ui.Image? image, String caption) {
  final k = size.width <= 150 ? 1.0 : size.width / 148;
  c.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFDFDFB));
  final hole = Rect.fromLTRB(7 * k, 7 * k, size.width - 7 * k, size.height - 27 * k);
  c.drawRect(hole, Paint()..color = const Color(0xFFD5DAE6));
  if (image != null) {
    final from = Size(image.width.toDouble(), image.height.toDouble());
    final fit = applyBoxFit(BoxFit.cover, from, hole.size);
    c.drawImageRect(
      image,
      Alignment.center.inscribe(fit.source, Offset.zero & from),
      hole,
      Paint()..filterQuality = FilterQuality.medium,
    );
    // Photo paper has a sheen, strongest in one corner.
    c.drawRect(
      hole,
      Paint()
        ..shader = ui.Gradient.linear(
          hole.topLeft,
          hole.bottomRight,
          const [Color(0x40FFFFFF), Color(0x0AFFFFFF), Color(0x00FFFFFF), Color(0x1AFFFFFF)],
          const [0, .34, .36, 1],
        ),
    );
  }
  if (caption.isNotEmpty) {
    final style = Type.hand.copyWith(fontSize: 14.5 * k, height: 1);
    final t = layText(
      caption,
      shrinkToFit(caption, style, size.width - 16 * k, least: .72),
      max: size.width - 14 * k,
    );
    t.paint(
      c,
      Offset((size.width - t.width) / 2, size.height - 27 * k + (27 * k - t.height) / 2),
    );
  }
}

const Size slipSize = Size(132, 128);
const Offset slipPin = Offset(66, 13);

/// A bill that has come round but still needs its amount.
Baked bakeSlip({required String title, required String when, required double scale}) =>
    Baked.draw(slipSize, scale, (c) {
      final w = slipSize.width, h = slipSize.height;
      final path = Path()..moveTo(0, 0);
      const n = 32;
      for (var i = 0; i <= n; i++) {
        path.lineTo(w * i / n, i.isEven ? 0 : 1.8);
      }
      for (var i = n; i >= 0; i--) {
        path.lineTo(w * i / n, h - 2 + (i.isEven ? 0 : 1.8));
      }
      path.close();
      c.drawPath(path, Paint()..color = paper);
      var y = 29.0;
      final name = title.toUpperCase();
      final t = layText(
        name,
        shrinkToFit(name, Type.till.copyWith(fontSize: 23), w - 16, least: .7),
        max: w - 16,
      );
      t.paint(c, Offset((w - t.width) / 2, y));
      y += t.height + 2;
      final s = layText(when, Type.till.copyWith(fontSize: 16), max: w - 12);
      s.paint(c, Offset((w - s.width) / 2, y));
      y += s.height + 7;
      final box = RRect.fromRectAndRadius(
        Rect.fromLTWH(12, y, w - 24, 26),
        const Radius.circular(4),
      );
      final dash = Paint()
        ..color = biro
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      for (final m in (Path()..addRRect(box)).computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 7) {
          c.drawPath(m.extractPath(d, math.min(d + 4, m.length)), dash);
        }
      }
      final q = layText('how much?', Type.hand.copyWith(fontSize: 16, height: 1));
      q.paint(c, Offset((w - q.width) / 2, y + (26 - q.height) / 2 + 1));
    });

const Size rollSize = Size(128, 132);
const Offset rollPin = Offset(64, 13);

/// The start of the month-end receipt, still curled from the printer.
Baked bakeRoll({required String month, required String total, required double scale}) =>
    Baked.draw(rollSize, scale, (c) {
      final w = rollSize.width, h = rollSize.height;
      final path = Path()..moveTo(0, 0);
      const n = 32;
      for (var i = 0; i <= n; i++) {
        path.lineTo(w * i / n, i.isEven ? 0 : 1.8);
      }
      path
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      c.drawPath(path, Paint()..color = paper);
      var y = 28.0;
      void line(String s, double size, {double gap = 1}) {
        final t = layText(
          s,
          shrinkToFit(s, Type.till.copyWith(fontSize: size), w - 16, least: .6),
          max: w - 14,
        );
        t.paint(c, Offset((w - t.width) / 2, y));
        y += t.height + gap;
      }

      line(month.toUpperCase(), 25);
      line('IS IN', 17, gap: 6);
      c.drawRect(Rect.fromLTWH(10, y, w - 20, 25), Paint()..color = thermal);
      final t = layText(
        total,
        shrinkToFit(
          total,
          Type.till.copyWith(fontSize: 21, color: paper),
          w - 30,
          least: .6,
        ),
        max: w - 26,
      );
      t.paint(c, Offset((w - t.width) / 2, y + (25 - t.height) / 2));
      y += 32;
      line('who did what?', 16);
    });
