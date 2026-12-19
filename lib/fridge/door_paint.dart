import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../theme/look.dart';
import 'magnets.dart';

const double doorRadius = 30;

/// Where the handle is bolted on. It is also the part you pull.
Rect handleRect(Size door) {
  final h = (door.height * .3).clamp(150.0, 240.0);
  return Rect.fromLTWH(door.width - 33, door.height * .345, 19, h);
}

/// The enamel itself. Nothing here moves, so it paints once.
class DoorPainter extends CustomPainter {
  const DoorPainter(this.enamel, {this.finish = Finish.gloss});
  final Enamel enamel;
  final Finish finish;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final door = RRect.fromRectAndRadius(rect, const Radius.circular(doorRadius));
    canvas.save();
    canvas.clipRRect(door);

    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          rect.topCenter,
          rect.bottomCenter,
          [
            Color.lerp(enamel.base, enamel.light, .55)!,
            enamel.base,
            Color.lerp(enamel.base, enamel.deep, .22)!,
          ],
          [0, .38, 1],
        ),
    );
    if (finish == Finish.twoTone) _lower(canvas, size);
    if (finish == Finish.speckled) specks(canvas, size);
    if (finish == Finish.brushed) _brush(canvas, size);
    // The door is pressed steel: slightly domed, so it darkens at the sides
    // and carries one tall soft highlight near the hinge.
    final soft = finish == Finish.brushed ? .55 : 1.0;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          rect.centerLeft,
          rect.centerRight,
          [
            enamel.deep.withValues(alpha: .6),
            enamel.deep.withValues(alpha: .1),
            const Color(0x00FFFFFF),
            enamel.light.withValues(alpha: .85 * soft),
            const Color(0x00FFFFFF),
            const Color(0x00FFFFFF),
            enamel.deep.withValues(alpha: .14),
            enamel.deep.withValues(alpha: .62),
          ],
          [0, .035, .06, .115, .24, .84, .95, 1],
        ),
    );
    if (finish != Finish.brushed) _window(canvas, size);
    // Lit top edge and shaded bottom edge of the pressing.
    canvas.drawRRect(
      door.deflate(1.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..shader = ui.Gradient.linear(
          rect.topCenter,
          rect.bottomCenter,
          [
            const Color(0xD9FFFFFF),
            const Color(0x26FFFFFF),
            enamel.deep.withValues(alpha: .25),
            enamel.deep.withValues(alpha: .9),
          ],
          [0, .12, .8, 1],
        ),
    );
    canvas.restore();
    _badge(canvas, size);
    _handle(canvas, handleRect(size));
  }

  /// A white lower door under a chrome strip, as on fridges from the fifties.
  void _lower(Canvas canvas, Size size) {
    final y = (size.height * .675).roundToDouble();
    final r = Rect.fromLTRB(0, y, size.width, size.height);
    canvas.drawRect(
      r,
      Paint()
        ..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, [
          const Color(0xFFFBFCFA),
          Color.lerp(const Color(0xFFF3F5F2), enamel.light, .25)!,
          Color.lerp(const Color(0xFFDADFDD), enamel.base, .3)!,
        ], [0, .6, 1]),
    );
    final strip = Rect.fromLTWH(0, y - 6, size.width, 12);
    canvas.drawRect(
      strip.shift(const Offset(0, 5)),
      Paint()
        ..color = const Color(0x4D161A3C)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawRect(
      strip,
      Paint()
        ..shader = ui.Gradient.linear(
          strip.topCenter,
          strip.bottomCenter,
          chromeColors,
          chromeStops,
        ),
    );
  }

  /// Enamel mug speckle, flicked on with a brush. Same seed every time.
  void specks(Canvas canvas, Size size) {
    final r = math.Random(7);
    final dark = enamel.base.computeLuminance() < .3;
    final main = dark ? const Color(0xFFFFFFFF) : Color.lerp(enamel.deep, ink, .45)!;
    final other = dark ? enamel.light : const Color(0xFFFFFFFF);
    final n = (size.width * size.height / 430).round().clamp(200, 2600);
    for (final (width, share, color, alpha) in [
      (1.3, .5, main, .5),
      (2.2, .3, main, .55),
      (3.6, .09, main, .5),
      (1.8, .25, other, .75),
    ]) {
      final points = [
        for (var i = 0; i < n * share; i++)
          Offset(r.nextDouble() * size.width, r.nextDouble() * size.height),
      ];
      canvas.drawPoints(
        ui.PointMode.points,
        points,
        Paint()
          ..color = color.withValues(alpha: alpha)
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  /// Fine scratches up and down, and the broad soft bands they make of light.
  void _brush(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width, size.height * .12),
          [
            const Color(0x00FFFFFF),
            const Color(0x66FFFFFF),
            enamel.deep.withValues(alpha: .18),
            const Color(0x47FFFFFF),
            enamel.deep.withValues(alpha: .24),
            const Color(0x2EFFFFFF),
          ],
          const [0, .2, .42, .62, .82, 1],
        ),
    );
    final r = math.Random(11);
    for (final (color, share) in [
      (const Color(0x2BFFFFFF), 1.1),
      (enamel.deep.withValues(alpha: .16), 1.0),
      (const Color(0x4DFFFFFF), .25),
    ]) {
      final lines = <Offset>[];
      for (var i = 0; i < size.width * share; i++) {
        final x = r.nextDouble() * size.width;
        final y = r.nextDouble() * size.height * 1.2 - size.height * .2;
        final long = size.height * (.12 + r.nextDouble() * .5);
        lines
          ..add(Offset(x, y))
          ..add(Offset(x, y + long));
      }
      canvas.drawPoints(
        ui.PointMode.lines,
        lines,
        Paint()
          ..color = color
          ..strokeWidth = .8,
      );
    }
  }

  /// The kitchen window, stretched by the curve of the door.
  void _window(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.save();
    canvas.translate(w * .6, h * .02);
    canvas.skew(-.22, 0);
    const gap = 7.0;
    final pw = w * .13, ph = h * .085;
    for (var i = 0; i < 2; i++) {
      for (var j = 0; j < 3; j++) {
        final r = Rect.fromLTWH(i * (pw + gap), j * (ph + gap), pw, ph);
        canvas.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(5)),
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(0, 0),
              Offset(0, ph * 3 + gap * 2),
              const [Color(0x57FFFFFF), Color(0x05FFFFFF)],
            )
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
        );
      }
    }
    canvas.restore();
    // Floor bounce low on the door.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * .45, h * 1.01), width: w * 1.2, height: h * .16),
      Paint()
        ..color = enamel.light.withValues(alpha: .42)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26),
    );
  }

  void _badge(Canvas canvas, Size size) {
    final at = Offset(20, size.height - 42);
    TextStyle style(Paint p) =>
        TextStyle(fontFamily: 'Bagel', fontSize: 27, height: 1, foreground: p);
    void word(Offset o, Paint p) => layText('siz', style(p)).paint(canvas, at + o);
    word(
      const Offset(1, 3.4),
      Paint()
        ..color = enamel.deep
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.4),
    );
    for (final d in const [1.6, 1.1, .6]) {
      word(Offset(0, d), Paint()..color = const Color(0xFF5B6678));
    }
    word(
      Offset.zero,
      Paint()
        ..shader = ui.Gradient.linear(
          at + const Offset(0, 3),
          at + const Offset(0, 25),
          const [Color(0xFFFFFFFF), Color(0xFFE6EBF0), Color(0xFFAFBAC7), Color(0xFFEFF3F6)],
          const [0, .45, .62, 1],
        ),
    );
  }

  void _handle(Canvas canvas, Rect r) {
    final bar = RRect.fromRectAndRadius(r, Radius.circular(r.width / 2));
    // Two shadows: tight where it is bolted on, wide where it stands off.
    canvas.drawRRect(
      bar.shift(const Offset(-5, 11)),
      Paint()
        ..color = enamel.deep.withValues(alpha: .75)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    for (final y in [r.top + 20, r.bottom - 20]) {
      final foot = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(r.center.dx, y), width: r.width + 10, height: 24),
        const Radius.circular(8),
      );
      canvas.drawRRect(
        foot.shift(const Offset(0, 2.4)),
        Paint()
          ..color = enamel.deep
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
      canvas.drawRRect(
        foot,
        Paint()
          ..shader = ui.Gradient.linear(
            foot.outerRect.topCenter,
            foot.outerRect.bottomCenter,
            chromeColors,
            chromeStops,
          ),
      );
    }
    canvas.drawRRect(
      bar,
      Paint()
        ..shader = ui.Gradient.linear(
          r.centerLeft,
          r.centerRight,
          const [
            Color(0xFF8E99A8),
            Color(0xFFF7FAFC),
            Color(0xFFFFFFFF),
            Color(0xFFAAB5C2),
            Color(0xFF566172),
            Color(0xFF7E8998),
            Color(0xFFDDE4EA),
          ],
          const [0, .16, .34, .52, .7, .86, 1],
        ),
    );
    // Cap shading at the ends, and a hint of enamel in the chrome.
    canvas.drawRRect(
      bar,
      Paint()
        ..shader = ui.Gradient.linear(
          r.topCenter,
          r.bottomCenter,
          [
            const Color(0x8CFFFFFF),
            const Color(0x00FFFFFF),
            enamel.base.withValues(alpha: .16),
            const Color(0x661E2640),
          ],
          [0, .08, .8, 1],
        ),
    );
    canvas.drawRRect(
      bar.deflate(.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x473A4560),
    );
  }

  @override
  bool shouldRepaint(DoorPainter old) =>
      old.enamel != enamel || old.finish != finish;
}
