import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../fridge/art/glyphs.dart';
import '../fridge/door_paint.dart';
import '../fridge/hanging.dart';
import '../fridge/magnets.dart';
import '../theme/look.dart';
import '../widgets/controls.dart';
import 'wall.dart';

/// Where everything stands when there is room for a whole kitchen.
class KitchenPlan {
  KitchenPlan(Size size) {
    final w = size.width, h = size.height;
    final top = h < 640 ? 18.0 : 28.0;
    final doorH = h - top - (h < 640 ? 16 : 26);
    final doorW = math.min(math.min(560.0, doorH * .635), w * .45);
    final left = (w * .042).clamp(22.0, 90.0);
    door = Rect.fromLTWH(left, top, doorW, doorH);
    counter = h - (h * .12).clamp(64.0, 118.0);
    final x0 = door.right + 20 + (w * .028).clamp(20.0, 60.0);
    final x1 = w - (w * .028).clamp(20.0, 70.0);
    final room = x1 - x0;
    hasTill = room >= 720 && h >= 540;
    final tillW = hasTill ? (room * .4).clamp(300.0, 352.0) : 0.0;
    final gap = hasTill ? math.min(60.0, room * .045) : 0.0;
    final pageW = math.min(room - tillW - gap, 620.0);
    // On a very wide screen the spare room goes evenly between the things.
    final spare = math.max(0.0, room - pageW - gap - tillW);
    rail = Rect.fromLTWH(x0, h < 640 ? 12 : 20, pageW + spare / 2 + gap + tillW, railHeight);
    page = Rect.fromLTRB(x0, rail.bottom + 6, x0 + pageW, h);
    till = hasTill
        ? Rect.fromLTWH(
            page.right + gap + spare / 2,
            rail.bottom,
            tillW,
            counter + 20 - rail.bottom,
          )
        : null;
  }

  static const double railHeight = 106;
  late final Rect door;

  /// The back edge of the worktop.
  late final double counter;
  late final bool hasTill;
  late final Rect rail;
  late final Rect page;
  late final Rect? till;
}

/// Behind everything: tiles, sun, and the body of the fridge.
class KitchenBack extends CustomPainter {
  const KitchenBack(this.enamel, this.plan);
  final Enamel enamel;
  final KitchenPlan plan;

  @override
  void paint(Canvas canvas, Size size) {
    TilePainter(enamel, light: true, tile: 66).paint(canvas, size);
    final d = plan.door;
    final body = RRect.fromRectAndCorners(
      Rect.fromLTRB(d.left - 7, d.top - 9, d.right + 18, size.height + 40),
      topLeft: const Radius.circular(doorRadius + 4),
      topRight: const Radius.circular(doorRadius + 8),
    );
    for (final (by, blur, a) in const [
      (Offset(16, 10), 10.0, .24),
      (Offset(46, 26), 34.0, .22),
    ]) {
      canvas.drawRRect(
        body.shift(by),
        Paint()
          ..color = Color.fromRGBO(26, 32, 78, a)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );
    }
    canvas.drawRRect(
      body,
      Paint()
        ..shader = ui.Gradient.linear(
          body.outerRect.centerLeft,
          body.outerRect.centerRight,
          [
            enamel.deep,
            enamel.base,
            enamel.base,
            Color.lerp(enamel.base, enamel.deep, .5)!,
            Color.lerp(enamel.deep, ink, .22)!,
          ],
          [0, .03, .94, .972, 1],
        ),
    );
    canvas.drawRRect(
      body.deflate(1.2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..shader = ui.Gradient.linear(
          body.outerRect.topCenter,
          Offset(body.center.dx, body.top + 120),
          const [Color(0xB3FFFFFF), Color(0x00FFFFFF)],
        ),
    );
    // The gap the door closes into.
    canvas.drawRRect(
      RRect.fromRectAndRadius(d.inflate(1.8), const Radius.circular(doorRadius + 1.5)),
      Paint()..color = Color.lerp(enamel.deep, ink, .55)!,
    );
    // Hinge, top left.
    final hinge = RRect.fromRectAndRadius(
      Rect.fromLTWH(d.left + 16, d.top - 12, 46, 11),
      const Radius.circular(5),
    );
    canvas.drawRRect(
      hinge,
      Paint()
        ..shader = ui.Gradient.linear(
          hinge.outerRect.topCenter,
          hinge.outerRect.bottomCenter,
          chromeColors,
          chromeStops,
        ),
    );
    // Kick plate.
    final foot = Rect.fromLTRB(d.left - 3, d.bottom + 7, d.right + 12, size.height);
    canvas.drawRect(foot, Paint()..color = const Color(0xFF262D5E));
    for (var y = foot.top + 5; y < foot.bottom; y += 7) {
      canvas.drawRect(
        Rect.fromLTRB(foot.left, y, foot.right, y + 2.6),
        Paint()..color = const Color(0xFF181E48),
      );
    }
  }

  @override
  bool shouldRepaint(KitchenBack old) => old.enamel != enamel || old.plan.door != plan.door;
}

/// In front of the page: the worktop it goes behind, and the cupboards.
class Worktop extends CustomPainter {
  const Worktop(this.enamel, this.left);
  final Enamel enamel;

  /// Where it starts, beside the fridge.
  final double left;

  static const double _depth = 30;
  static const double _edge = 15;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final top = Rect.fromLTRB(left, 0, w, _depth);
    // What stands against the wall is in the worktop's bounce and shade.
    canvas.drawRect(
      Rect.fromLTRB(left, -16, w, 0),
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, -16), Offset.zero, const [
          Color(0x00202860),
          Color(0x2E202860),
        ]),
    );
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(left, 0, w, _depth + _edge));
    canvas.drawRect(
      top,
      Paint()
        ..shader = ui.Gradient.linear(top.topCenter, top.bottomCenter, const [
          Color(0xFFE3E5E4),
          Color(0xFFF8F8F5),
        ]),
    );
    final edge = Rect.fromLTRB(left, _depth, w, _depth + _edge);
    canvas.drawRect(
      edge,
      Paint()
        ..shader = ui.Gradient.linear(
          edge.topCenter,
          edge.bottomCenter,
          const [Color(0xFFFFFFFF), Color(0xFFDDE0E1), Color(0xFFB4BAC2)],
          const [0, .35, 1],
        ),
    );
    // Terrazzo: chips of every magnet colour, ground flat.
    final rand = math.Random(9);
    final n = ((w - left) / 5.2).round();
    for (var i = 0; i < n; i++) {
      final at = Offset(
        left + rand.nextDouble() * (w - left),
        rand.nextDouble() * (_depth + _edge),
      );
      final big = 1.6 + math.pow(rand.nextDouble(), 2) * 6;
      final flat = at.dy < _depth ? .5 : .85;
      final chip = Path();
      final corners = 4 + rand.nextInt(3);
      final spin = rand.nextDouble() * math.pi;
      for (var k = 0; k < corners; k++) {
        final a = spin + k * 2 * math.pi / corners;
        final q =
            at + Offset(math.cos(a), math.sin(a) * flat) * big * (.65 + rand.nextDouble() * .5);
        k == 0 ? chip.moveTo(q.dx, q.dy) : chip.lineTo(q.dx, q.dy);
      }
      final c = plastics[rand.nextInt(plastics.length)].face;
      canvas.drawPath(
        chip..close(),
        Paint()..color = Color.lerp(c, const Color(0xFFF2F2EE), at.dy < _depth ? .42 : .52)!,
      );
    }
    canvas.drawRect(
      Rect.fromLTRB(left, _depth - .8, w, _depth + 1),
      Paint()..color = const Color(0xCCFFFFFF),
    );
    canvas.restore();

    const under = _depth + _edge;
    final doors = Rect.fromLTRB(left, under, w, size.height);
    final wood = Color.lerp(enamel.wall, ink, .62)!;
    canvas.drawRect(doors, Paint()..color = wood);
    final n2 = math.max(2, ((w - left) / 210).round());
    final each = (w - left) / n2;
    for (var i = 0; i < n2; i++) {
      final r = Rect.fromLTRB(
        left + i * each + 4,
        under + 9,
        left + (i + 1) * each - 4,
        size.height + 40,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(5)),
        Paint()..color = Color.lerp(wood, Colors.white, .1)!,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r.deflate(.8), const Radius.circular(5)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..shader = ui.Gradient.linear(r.topCenter, Offset(r.center.dx, r.top + 40), const [
            Color(0x59FFFFFF),
            Color(0x14FFFFFF),
          ]),
      );
      final pull = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(r.center.dx, r.top + 17),
          width: math.min(72, each * .4),
          height: 8,
        ),
        const Radius.circular(4),
      );
      canvas
        ..drawRRect(
          pull.shift(const Offset(0, 4)),
          Paint()
            ..color = const Color(0x80101438)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4),
        )
        ..drawRRect(
          pull,
          Paint()
            ..shader = ui.Gradient.linear(
              pull.outerRect.topCenter,
              pull.outerRect.bottomCenter,
              chromeColors,
              chromeStops,
            ),
        );
    }
    canvas.drawRect(
      Rect.fromLTRB(left, under, w, under + 12),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, under),
          const Offset(0, under + 12),
          const [Color(0x99101438), Color(0x00101438)],
        ),
    );
    // The side of the fridge keeps the light off this end.
    canvas.drawRect(
      Rect.fromLTRB(left, 0, left + 46, size.height),
      Paint()
        ..shader = ui.Gradient.linear(Offset(left, 0), Offset(left + 46, 0), const [
          Color(0x4D161C4C),
          Color(0x00161C4C),
        ]),
    );
  }

  @override
  bool shouldRepaint(Worktop old) => old.enamel != enamel || old.left != left;
}

/// One plate on the rail.
class RailItem {
  const RailItem(
    this.glyph,
    this.label, {
    required this.on,
    required this.onTap,
    this.loud = false,
  });
  final Glyph glyph;
  final String label;
  final bool on;
  final VoidCallback onTap;
  final bool loud;
}

/// The utensil rail. Its enamel plates are the way around the flat.
class KitchenRail extends StatelessWidget {
  const KitchenRail({super.key, required this.items, required this.towel});
  final List<RailItem> items;
  final Color towel;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final each = math.min(106.0, (box.maxWidth - 24) / items.length);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _RodPainter(box.maxWidth - each * items.length > 120 ? towel : null),
            ),
          ),
          Positioned(
            left: 16,
            top: 0,
            bottom: 0,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final i in items)
                  SizedBox(
                    width: each,
                    child: _Plate(item: i),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _RodPainter extends CustomPainter {
  const _RodPainter(this.towel);

  /// The colour of the checks, when there is room for a tea towel.
  final Color? towel;

  @override
  void paint(Canvas canvas, Size size) {
    const y = 15.0;
    final rod = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, y - 4.5, size.width, 9),
      const Radius.circular(4.5),
    );
    canvas.drawRRect(
      rod.shift(const Offset(5, 12)),
      Paint()
        ..color = const Color(0x38161A3C)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    for (final x in [26.0, size.width - 26]) {
      canvas.drawCircle(
        Offset(x, y + 2),
        12,
        Paint()
          ..color = const Color(0x40161A3C)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(
        Offset(x, y),
        11,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, y - 11),
            Offset(0, y + 11),
            chromeColors,
            chromeStops,
          ),
      );
    }
    if (towel != null) _towel(canvas, towel!, size.width - 100, y);
    canvas.drawRRect(
      rod,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, y - 4.5),
          const Offset(0, y + 4.5),
          chromeColors,
          chromeStops,
        ),
    );
  }

  void _towel(Canvas canvas, Color check, double x, double y) {
    const w = 70.0;
    for (final (from, long, shade) in const [(6.0, 92.0, .16), (0.0, 118.0, 0.0)]) {
      final path = Path()
        ..moveTo(x + from, y - 5)
        ..lineTo(x + from + w, y - 5)
        ..cubicTo(
          x + from + w + 2,
          y + 30,
          x + from + w - 3,
          y + long * .6,
          x + from + w,
          y + long,
        )
        ..quadraticBezierTo(x + from + w * .75, y + long + 4, x + from + w * .5, y + long)
        ..quadraticBezierTo(x + from + w * .25, y + long - 4, x + from, y + long + 1)
        ..cubicTo(x + from + 3, y + long * .6, x + from - 2, y + 30, x + from, y - 5)
        ..close();
      canvas.drawPath(
        path.shift(const Offset(5, 9)),
        Paint()
          ..color = const Color(0x33161A3C)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.save();
      canvas.clipPath(path);
      canvas.drawPaint(Paint()..color = const Color(0xFFFCFBF6));
      final band = Paint()..color = check.withValues(alpha: .5);
      for (var i = 0.0; i < w + 12; i += 20) {
        canvas.drawRect(Rect.fromLTWH(x + from + i + 4, y - 6, 10, long + 14), band);
      }
      for (var j = 0.0; j < long + 14; j += 20) {
        canvas.drawRect(Rect.fromLTWH(x - 4, y + j, w + 20, 10), band);
      }
      // Folds.
      final r = Rect.fromLTWH(x + from, y, w, long);
      canvas.drawRect(
        r.inflate(6),
        Paint()
          ..shader = ui.Gradient.linear(
            r.centerLeft,
            r.centerRight,
            [
              const Color(0x24202860),
              const Color(0x00202860),
              const Color(0x1F202860),
              const Color(0x00FFFFFF),
              const Color(0x2E202860),
            ],
            const [0, .22, .46, .66, 1],
          ),
      );
      if (shade > 0) {
        canvas.drawPaint(Paint()..color = Color.fromRGBO(32, 40, 96, shade));
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_RodPainter old) => old.towel != towel;
}

class _Plate extends StatefulWidget {
  const _Plate({required this.item});
  final RailItem item;

  @override
  State<_Plate> createState() => _PlateState();
}

class _PlateState extends State<_Plate> with SingleTickerProviderStateMixin {
  final Spring _swing = Spring(0, stiffness: 70, damping: 3.1);
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = _last == Duration.zero ? 1 / 60 : (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (!_swing.step(dt)) _ticker.stop();
    setState(() {});
  }

  void _push(double by) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _swing.speed += by;
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.item;
    final on = i.on;
    final face = i.loud
        ? plastics[0].face
        : on
        ? ink
        : const Color(0xFFFBFCFA);
    final text = on || i.loud ? Colors.white : ink;
    return MouseRegion(
      onEnter: (e) => _push(e.localPosition.dx > 50 ? -1 : 1),
      child: Transform(
        alignment: Alignment.topCenter,
        transform: Matrix4.identity()
          ..translateByDouble(0, 14, 0, 1)
          ..rotateZ(_swing.value)
          ..translateByDouble(0, -14, 0, 1),
        child: Press(
          onTap: () {
            _push(1.9);
            i.onTap();
          },
          selected: i.loud ? null : on,
          label: i.label,
          radius: 10,
          child: LayoutBuilder(
            builder: (context, box) => Padding(
              padding: EdgeInsets.symmetric(horizontal: box.maxWidth < 74 ? 2 : 4),
              child: CustomPaint(
                painter: _PlatePainter(face, on || i.loud ? Colors.white : ink),
                child: SizedBox(
                  height: 102,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      box.maxWidth < 74 ? 3 : 5,
                      44,
                      box.maxWidth < 74 ? 3 : 5,
                      6,
                    ),
                    child: Column(
                      children: [
                        GlyphIcon(i.glyph, color: text, size: 25),
                        const SizedBox(height: 3),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              i.label,
                              maxLines: 1,
                              style: Type.strong.copyWith(
                                // One size for all the signs, narrow ones included.
                                fontSize: box.maxWidth < 74 ? 11.5 : 14.5,
                                height: 1.1,
                                color: text,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An enamel sign on an S-hook.
class _PlatePainter extends CustomPainter {
  const _PlatePainter(this.face, this.rim);
  final Color face;
  final Color rim;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final plate = RRect.fromRectAndRadius(
      Rect.fromLTRB(0, 31, size.width, size.height - 2),
      const Radius.circular(9),
    );
    for (final (by, blur, a) in const [(Offset(1, 2.5), 2.0, .3), (Offset(5, 11), 8.0, .2)]) {
      canvas.drawRRect(
        plate.shift(by),
        Paint()
          ..color = Color.fromRGBO(22, 26, 60, a)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );
    }
    canvas.drawRRect(
      plate,
      Paint()
        ..shader = ui.Gradient.linear(
          plate.outerRect.topLeft,
          plate.outerRect.bottomRight,
          [Color.lerp(face, Colors.white, .2)!, face, Color.lerp(face, ink, .1)!],
          const [0, .4, 1],
        ),
    );
    canvas.drawRRect(
      plate.deflate(3.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = rim,
    );
    // Fired enamel is thick: a bright line where it rolls over the edge.
    canvas.drawRRect(
      plate.deflate(.7),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..shader = ui.Gradient.linear(
          plate.outerRect.topCenter,
          plate.outerRect.bottomCenter,
          const [Color(0xE6FFFFFF), Color(0x33161A3C)],
        ),
    );
    canvas.drawCircle(Offset(x, 39), 3.6, Paint()..color = const Color(0xFF3B4260));
    final hook = Path()
      ..moveTo(x - 6.5, 16)
      ..arcToPoint(Offset(x + 6.5, 15), radius: const Radius.circular(6.5))
      ..cubicTo(x + 6.5, 25, x - 5, 22, x - 5, 33)
      ..arcToPoint(Offset(x + 2.6, 39), radius: const Radius.circular(5.4), clockwise: false);
    for (final (c, w, d) in const [
      (Color(0xFF4F5A6D), 4.4, 1.0),
      (Color(0xFFB7C1CD), 3.4, 0.0),
      (Color(0xFFFFFFFF), 1.2, -.7),
    ]) {
      canvas.drawPath(
        hook.shift(Offset(d * .6, d)),
        Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_PlatePainter old) => old.face != face || old.rim != rim;
}
