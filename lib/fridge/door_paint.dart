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
  const DoorPainter(this.enamel);
  final Enamel enamel;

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
    // The door is pressed steel: slightly domed, so it darkens at the sides
    // and carries one tall soft highlight near the hinge.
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
            enamel.light.withValues(alpha: .85),
            const Color(0x00FFFFFF),
            const Color(0x00FFFFFF),
            enamel.deep.withValues(alpha: .14),
            enamel.deep.withValues(alpha: .62),
          ],
          [0, .035, .06, .115, .24, .84, .95, 1],
        ),
    );
    _window(canvas, size);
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
  bool shouldRepaint(DoorPainter old) => old.enamel != enamel;
}

/// Tiled wall and the fridge body that shows when the door swings away.
class WallPainter extends CustomPainter {
  const WallPainter(this.enamel);
  final Enamel enamel;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = enamel.wall);
    const tile = 58.0;
    final light = Paint()
      ..color = const Color(0x8CFFFFFF)
      ..strokeWidth = 2.2;
    final dark = Paint()
      ..color = Color.lerp(enamel.wall, ink, .12)!
      ..strokeWidth = 1;
    final startX = (size.width / 2) % tile;
    for (var x = startX - tile; x < size.width + tile; x += tile) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), light);
      canvas.drawLine(Offset(x + 1.6, 0), Offset(x + 1.6, size.height), dark);
    }
    for (var y = 22.0; y < size.height; y += tile) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), light);
      canvas.drawLine(Offset(0, y + 1.6), Offset(size.width, y + 1.6), dark);
    }
  }

  @override
  bool shouldRepaint(WallPainter old) => old.enamel != enamel;
}
