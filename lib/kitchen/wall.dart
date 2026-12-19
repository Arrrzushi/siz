import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../fridge/art/sticker_art.dart';
import '../theme/look.dart';

/// Glazed tiles, here and there one that somebody painted.
class TilePainter extends CustomPainter {
  const TilePainter(this.enamel, {this.light = false, this.tile = 62});
  final Enamel enamel;

  /// Sun through the window, on walls with room for it.
  final bool light;
  final double tile;

  static const _painted = ['mango', 'chai', 'boba', 'star', 'samosa', 'heart'];

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.save();
    canvas.clipRect(r);
    canvas.drawRect(r, Paint()..color = enamel.wall);
    final startX = (size.width / 2) % tile - tile;
    const startY = -38.0;
    final rand = math.Random(21);
    final cols = (size.width / tile).ceil() + 2, rows = (size.height / tile).ceil() + 2;
    var motif = 0;
    final line = Color.lerp(enamel.wall, ink, .34)!;
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final at = Offset(startX + x * tile, startY + y * tile);
        final shade = rand.nextDouble();
        // No two tiles come out of the kiln the same.
        canvas.drawRect(
          at & Size(tile, tile),
          Paint()
            ..color = shade > .5
                ? Color.fromRGBO(255, 255, 255, (shade - .5) * .3)
                : ink.withValues(alpha: (.5 - shade) * .045),
        );
        if (light && (x * 7 + y * 11) % 23 == 5) {
          final art = Sticker.of(_painted[motif++ % _painted.length]).art!;
          canvas.save();
          canvas.translate(at.dx + tile * .22, at.dy + tile * .22);
          canvas.scale(tile * .56 / 64);
          art.paintBrushed(canvas, line);
          canvas.restore();
        }
      }
    }
    final pale = Paint()
      ..color = const Color(0x8CFFFFFF)
      ..strokeWidth = 2.2;
    final dark = Paint()
      ..color = Color.lerp(enamel.wall, ink, .13)!
      ..strokeWidth = 1;
    for (var x = 0; x <= cols; x++) {
      final at = startX + x * tile;
      canvas
        ..drawLine(Offset(at, 0), Offset(at, size.height), pale)
        ..drawLine(Offset(at + 1.6, 0), Offset(at + 1.6, size.height), dark);
    }
    for (var y = 0; y <= rows; y++) {
      final at = startY + y * tile;
      canvas
        ..drawLine(Offset(0, at), Offset(size.width, at), pale)
        ..drawLine(Offset(0, at + 1.6), Offset(size.width, at + 1.6), dark);
    }
    if (light) _sun(canvas, size);
    canvas.restore();
  }

  void _sun(Canvas canvas, Size size) {
    // Evening shade in the corners, then the window thrown across the wall.
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(size.width * .66, size.height * .3),
          size.width * .75,
          [const Color(0x00202860), const Color(0x00202860), const Color(0x24202860)],
          const [0, .45, 1],
        ),
    );
    canvas.save();
    canvas.translate(size.width * .58, -size.height * .06);
    canvas.transform((Matrix4.identity()..setEntry(0, 1, -.42)).storage);
    final glow = Paint()
      ..color = const Color(0x52FFFBE8)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    final w = size.height * .34, h = size.height * .44;
    for (var i = 0; i < 2; i++) {
      for (var j = 0; j < 2; j++) {
        canvas.drawRect(
          Rect.fromLTWH(i * (w + 20), j * (h + 20), w, h),
          glow,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(TilePainter old) =>
      old.enamel != enamel || old.light != light || old.tile != tile;
}

/// A sheet of paper taped to the wall. Pages are written on it.
class WallPaper extends Decoration {
  const WallPaper({this.tape = true, this.tucked = false});
  final bool tape;

  /// The foot goes behind the worktop, so there is no bottom edge to draw.
  final bool tucked;

  @override
  EdgeInsetsGeometry get padding => EdgeInsets.zero;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _WallPaperPainter(this);

  @override
  bool operator ==(Object other) =>
      other is WallPaper && other.tape == tape && other.tucked == tucked;

  @override
  int get hashCode => Object.hash(tape, tucked);
}

class _WallPaperPainter extends BoxPainter {
  _WallPaperPainter(this.look);
  final WallPaper look;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final r = offset & configuration.size!;
    final path = Path()..moveTo(r.left, r.top);
    path.lineTo(r.right, r.top + 1);
    path.lineTo(r.right, r.bottom);
    if (!look.tucked) {
      // Torn off a roll against a ruler.
      final n = (r.width / 9).floor();
      final rand = math.Random(3);
      for (var i = n - 1; i > 0; i--) {
        path.lineTo(r.left + r.width * i / n, r.bottom + (rand.nextDouble() - .5) * 2.6);
      }
    }
    path
      ..lineTo(r.left, r.bottom)
      ..close();
    for (final (d, blur, a) in const [(1.5, 1.6, .2), (8.0, 12.0, .17)]) {
      canvas.drawPath(
        path.shift(Offset(d * .5, d)),
        Paint()
          ..color = Color.fromRGBO(22, 26, 60, a)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );
    }
    canvas.drawPath(path, Paint()..color = const Color(0xFFFEFEFC));
    if (!look.tape) return;
    void strip(Offset at, double turn) {
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(turn);
      const w = 64.0, h = 21.0;
      final edge = Path()..moveTo(-w / 2, -h / 2);
      for (var i = 0; i <= 6; i++) {
        edge.lineTo(-w / 2 + (i.isEven ? 0 : 2.4), -h / 2 + h * i / 6);
      }
      for (var i = 6; i >= 0; i--) {
        edge.lineTo(w / 2 - (i.isEven ? 0 : 2.4), -h / 2 + h * i / 6);
      }
      edge.close();
      canvas
        ..drawPath(
          edge.shift(const Offset(.6, 1.4)),
          Paint()
            ..color = const Color(0x33161A3C)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.4),
        )
        ..drawPath(edge, Paint()..color = const Color(0xE6F6E3A6))
        ..drawRect(
          const Rect.fromLTWH(-w / 2 + 3, -h / 2 + 3, w - 6, 1.4),
          Paint()..color = const Color(0x66FFFFFF),
        );
      canvas.restore();
    }

    strip(Offset(r.left + 17, r.top + 6), -.62);
    strip(Offset(r.right - 17, r.top + 6), .62);
  }
}

/// Whether this page is written on paper on the wall. Boxes inside it become
/// ruled lines, and [fixed] paper stays still while its words scroll.
class OnPaper extends InheritedWidget {
  const OnPaper({super.key, required this.fixed, required super.child});
  final bool fixed;

  static OnPaper? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OnPaper>();

  @override
  bool updateShouldNotify(OnPaper old) => old.fixed != fixed;
}

/// A page made of slivers under one title.
class PaperPage extends StatelessWidget {
  const PaperPage({super.key, required this.title, required this.slivers, this.trailing});
  final String title;
  final List<Widget> slivers;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final fixed = OnPaper.of(context)?.fixed ?? false;
    final head = Padding(
      padding: EdgeInsets.fromLTRB(fixed ? 20 : 16, fixed ? 24 : 26, 14, 8),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: Type.title),
            ),
          ),
          ?trailing,
        ],
      ),
    );
    if (fixed) {
      return DecoratedBox(
        decoration: const WallPaper(tucked: true),
        child: Column(
          children: [
            head,
            Expanded(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00FFFFFF), Colors.white],
                ).createShader(Rect.fromLTWH(0, 0, r.width, 10)),
                child: CustomScrollView(
                  slivers: [
                    const SliverToBoxAdapter(child: SizedBox(height: 6)),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverMainAxisGroup(slivers: slivers),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 70)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
    final side = math.max(8.0, (MediaQuery.sizeOf(context).width - 640) / 2);
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).top + 16)),
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: side),
          sliver: DecoratedSliver(
            decoration: const WallPaper(),
            sliver: SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(child: head),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverMainAxisGroup(slivers: slivers),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 30)),
              ],
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 34)),
      ],
    );
  }
}

/// [PaperPage] for pages that are short enough to lay out in one go.
class PaperColumn extends StatelessWidget {
  const PaperColumn({super.key, required this.title, required this.children, this.trailing});
  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => PaperPage(
    title: title,
    trailing: trailing,
    slivers: [
      SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ],
  );
}
