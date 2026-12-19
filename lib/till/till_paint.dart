import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/look.dart';
import '../widgets/controls.dart';

/// Where the paper comes out, measured down from the top of the printer.
const double tillSlot = 15;

/// The lid, above the part with the keys on it.
const double tillLid = 34;

const Color lcdGlass = Color(0xFFC6D5AA);
const Color lcdInk = Color(0xFF1C2A1B);

/// A kitchen-counter receipt printer in the fridge's own enamel.
class TillPainter extends CustomPainter {
  const TillPainter(this.enamel, {this.foot = 0});
  final Enamel enamel;

  /// Extra height below the body, when it runs off the bottom of a phone.
  final double foot;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Offset.zero & size;
    final body = RRect.fromRectAndCorners(
      Rect.fromLTRB(0, 2, size.width, full.bottom + foot),
      topLeft: const Radius.circular(20),
      topRight: const Radius.circular(20),
      bottomLeft: Radius.circular(foot > 0 ? 0 : 16),
      bottomRight: Radius.circular(foot > 0 ? 0 : 16),
    );
    if (foot == 0) {
      // Tight where it touches the worktop, wide where the light is blocked.
      canvas.drawOval(
        Rect.fromLTRB(8, size.height - 10, size.width - 8, size.height + 9),
        Paint()
          ..color = const Color(0x73161A3C)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }
    canvas.drawRRect(
      body.shift(const Offset(6, 8)),
      Paint()
        ..color = const Color(0x40161A3C)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.save();
    canvas.clipRRect(body);
    final front = Rect.fromLTRB(0, tillLid, size.width, full.bottom + foot);
    canvas.drawRect(
      front,
      Paint()
        ..shader = ui.Gradient.linear(
          front.topCenter,
          front.bottomCenter,
          const [Color(0xFFFCFDFC), Color(0xFFEEF1F0), Color(0xFFD3DADF)],
          const [0, .5, 1],
        ),
    );
    final lid = Rect.fromLTWH(0, 0, size.width, tillLid);
    canvas.drawRect(
      lid,
      Paint()
        ..shader = ui.Gradient.linear(lid.topCenter, lid.bottomCenter, [
          enamel.light,
          enamel.base,
          Color.lerp(enamel.base, enamel.deep, .55)!,
        ], const [0, .45, 1]),
    );
    // The seam between lid and body.
    canvas.drawRect(
      Rect.fromLTWH(0, tillLid - 1, size.width, 2),
      Paint()..color = enamel.deep.withValues(alpha: .8),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, tillLid + 1, size.width, 1.6),
      Paint()..color = const Color(0xE6FFFFFF),
    );
    // Sides turn away from the light.
    canvas.drawRect(
      full,
      Paint()
        ..shader = ui.Gradient.linear(full.centerLeft, full.centerRight, const [
          Color(0x33304060),
          Color(0x00304060),
          Color(0x00304060),
          Color(0x3D304060),
        ], const [0, .035, .955, 1]),
    );
    // The slot, dark inside.
    final slot = RRect.fromRectAndRadius(
      Rect.fromLTRB(14, tillSlot - 5, size.width - 14, tillSlot + 5),
      const Radius.circular(5),
    );
    canvas.drawRRect(slot, Paint()..color = const Color(0xFF23283A));
    canvas.drawRRect(
      slot,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = enamel.deep,
    );
    canvas.restore();
    canvas.drawRRect(
      body.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..shader = ui.Gradient.linear(full.topCenter, full.bottomCenter, const [
          Color(0xD9FFFFFF),
          Color(0x33FFFFFF),
          Color(0x00FFFFFF),
        ], const [0, .3, 1]),
    );
  }

  @override
  bool shouldRepaint(TillPainter old) => old.enamel != enamel || old.foot != foot;
}

/// The steel edge the paper is torn against. Painted over the paper.
class CutterPainter extends CustomPainter {
  const CutterPainter(this.enamel);
  final Enamel enamel;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final teeth = Path()..moveTo(16, tillSlot + 1);
    const tooth = 5.0;
    final n = ((w - 32) / tooth).floor();
    for (var i = 0; i <= n; i++) {
      teeth.lineTo(16 + (w - 32) * i / n, tillSlot + (i.isEven ? 1.2 : -1.6));
    }
    teeth
      ..lineTo(w - 16, tillSlot + 7)
      ..lineTo(16, tillSlot + 7)
      ..close();
    canvas.drawPath(
      teeth,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, tillSlot - 2),
          const Offset(0, tillSlot + 7),
          const [Color(0xFFFFFFFF), Color(0xFFC4CED8), Color(0xFF727E8E)],
          const [0, .45, 1],
        ),
    );
    canvas.drawRect(
      Rect.fromLTWH(14, tillSlot + 6.6, w - 28, 1.4),
      Paint()..color = enamel.deep.withValues(alpha: .7),
    );
  }

  @override
  bool shouldRepaint(CutterPainter old) => old.enamel != enamel;
}

/// A chunky key. It goes down when pressed, like every button in the app.
class KeyCap extends StatelessWidget {
  const KeyCap({
    super.key,
    required this.onTap,
    required this.child,
    required this.label,
    this.face = Colors.white,
    this.side = const Color(0xFFA7B0BF),
    this.height = 44,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
    this.selected,
  });
  final VoidCallback? onTap;
  final Widget child;
  final String label;
  final Color face;
  final Color side;
  final double height;
  final EdgeInsets padding;
  final bool? selected;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    label: label,
    selected: selected,
    radius: 10,
    builder: (context, down, child) => TweenAnimationBuilder<double>(
      tween: Tween(end: down ? 1 : 0),
      duration: Duration(milliseconds: down ? 40 : 130),
      curve: Curves.easeOut,
      builder: (context, t, _) => CustomPaint(
        painter: _KeyPainter(face, side, t),
        child: Padding(
          padding: EdgeInsets.only(top: t * 3, bottom: 4 - t * 3),
          child: child,
        ),
      ),
    ),
    child: Container(
      constraints: BoxConstraints(minHeight: height, minWidth: 44),
      padding: padding,
      alignment: Alignment.center,
      child: child,
    ),
  );
}

class _KeyPainter extends CustomPainter {
  const _KeyPainter(this.face, this.side, this.t);
  final Color face;
  final Color side;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    const r = Radius.circular(10);
    final h = size.height - 4;
    final base = RRect.fromRectAndRadius(Rect.fromLTWH(0, 4, size.width, h), r);
    final top = RRect.fromRectAndRadius(Rect.fromLTWH(0, t * 3, size.width, h), r);
    canvas
      ..drawRRect(
        base.shift(const Offset(0, 1.5)),
        Paint()
          ..color = const Color(0x38161A3C)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      )
      ..drawRRect(base, Paint()..color = side)
      ..drawRRect(
        top,
        Paint()
          ..shader = ui.Gradient.linear(
            top.outerRect.topCenter,
            top.outerRect.bottomCenter,
            [Color.lerp(face, Colors.white, .22)!, face],
          ),
      )
      ..drawRRect(
        top.deflate(.6),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Color.lerp(side, face, .35)!,
      );
  }

  @override
  bool shouldRepaint(_KeyPainter old) =>
      old.t != t || old.face != face || old.side != side;
}

/// Paper standing up out of the slot. [fed] is how much of it has come out,
/// and [away] is how far it has been taken since it was cut.
class FeedPainter extends CustomPainter {
  const FeedPainter({
    required this.draw,
    required this.sheet,
    required this.fed,
    required this.slot,
    this.scale = 1,
    this.away = 0,
    this.sway = 0,
  });

  /// Paints the sheet with its top left at the origin.
  final void Function(Canvas) draw;
  final Size sheet;
  final double fed;

  /// Where the slot is in this canvas.
  final double slot;
  final double scale;
  final double away;
  final double sway;

  @override
  void paint(Canvas canvas, Size size) {
    if (fed <= 1 || away >= 1) return;
    canvas.save();
    if (away == 0) {
      canvas.clipRect(Rect.fromLTRB(-40, -4000, size.width + 40, slot));
    } else {
      canvas.saveLayer(
        null,
        Paint()..color = Color.fromRGBO(255, 255, 255, 1 - away * away),
      );
    }
    canvas.translate(size.width / 2 + away * away * 26, slot - away * 120);
    canvas.rotate(sway + away * .09);
    canvas.scale(scale * (1 - away * .08));
    canvas.translate(-sheet.width / 2, -fed);
    final r = Rect.fromLTWH(0, 0, sheet.width, fed);
    canvas.drawRect(
      r.translate(5, 5),
      Paint()
        ..color = const Color(0x33161A3C)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(-4, -4, sheet.width + 4, fed));
    draw(canvas);
    // It bends back a little as it comes up, so the foot is in shade.
    canvas.drawRect(
      Rect.fromLTRB(0, math.max(0, fed - 46), sheet.width, fed),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, fed - 46), Offset(0, fed), const [
          Color(0x00303A60),
          Color(0x2E303A60),
        ]),
    );
    canvas.restore();
    if (away != 0) canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(FeedPainter old) => true;
}

/// Pale glass with dark segments behind it.
class LcdGlass extends StatelessWidget {
  const LcdGlass({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _LcdPainter(),
    child: child,
  );
}

class _LcdPainter extends CustomPainter {
  const _LcdPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(11));
    canvas.drawRRect(
      r.shift(const Offset(0, 1.5)),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    canvas.drawRRect(r, Paint()..color = const Color(0xFF2A3142));
    final glass = r.deflate(5);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(glass.outerRect, const Radius.circular(6)));
    canvas.drawRect(
      glass.outerRect,
      Paint()
        ..shader = ui.Gradient.linear(
          glass.outerRect.topLeft,
          glass.outerRect.bottomRight,
          const [Color(0xFFD3DFB9), lcdGlass, Color(0xFFB7C899)],
          const [0, .5, 1],
        ),
    );
    // The bezel stands above the glass.
    canvas.drawRect(
      Rect.fromLTWH(glass.left, glass.top, glass.width, 7),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, glass.top),
          Offset(0, glass.top + 7),
          const [Color(0x59222B18), Color(0x00222B18)],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LcdPainter old) => false;
}
