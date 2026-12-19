import 'package:flutter/widgets.dart';
import 'package:path_parsing/path_parsing.dart';

import '../../theme/look.dart';

/// One drawing on a 64 by 64 grid: flat fills under one weight of biro line.
class Art {
  Art(this.layers);

  /// Back to front.
  final List<Layer> layers;

  late final List<(Path, Layer)> _paths = [
    for (final l in layers) (svgPath(l.d), l),
  ];

  static const double grid = 64;
  static const double line = 2.6;

  /// The outer silhouette grown by [by], for die-cut borders and shadows.
  void paintSilhouette(Canvas canvas, Color color, {double by = 4}) {
    final fill = Paint()..color = color;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = line + by * 2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    for (final (path, layer) in _paths) {
      if (layer.fill != null) canvas.drawPath(path, fill);
      if (layer.outline || layer.fill == null) canvas.drawPath(path, stroke);
    }
  }

  void paint(Canvas canvas, {Color lineColor = ink}) {
    final stroke = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = line
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    for (final (path, layer) in _paths) {
      if (layer.fill != null) canvas.drawPath(path, Paint()..color = layer.fill!);
      if (layer.outline) {
        canvas.drawPath(path, stroke..strokeWidth = layer.weight ?? line);
      }
    }
  }

  /// Just the outlines, as if painted on a tile with a thin brush.
  void paintBrushed(Canvas canvas, Color color) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    for (final (path, layer) in _paths) {
      if (layer.outline) {
        canvas.drawPath(path, stroke..strokeWidth = (layer.weight ?? line) * .8);
      }
    }
  }

  /// Just the outlines, dashed. Used for things that are missing.
  void paintGhost(Canvas canvas, Color color) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final (path, layer) in _paths) {
      if (!layer.outline || layer.detail) continue;
      for (final m in path.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 6.4) {
          canvas.drawPath(
            m.extractPath(d, (d + 3.2).clamp(0, m.length)),
            stroke,
          );
        }
      }
    }
  }
}

class Layer {
  const Layer(
    this.d, {
    this.fill,
    this.outline = true,
    this.weight,
    this.detail = false,
  });

  /// SVG path data.
  final String d;
  final Color? fill;
  final bool outline;
  final double? weight;

  /// Inner marks that are skipped in the ghost outline.
  final bool detail;
}

/// SVG path data for a circle, so drawings can stay plain strings.
String circle(double cx, double cy, double r, [double? ry]) {
  final b = ry ?? r;
  const k = 0.5523;
  return 'M${cx - r} $cy'
      'C${cx - r} ${cy - b * k} ${cx - r * k} ${cy - b} $cx ${cy - b}'
      'C${cx + r * k} ${cy - b} ${cx + r} ${cy - b * k} ${cx + r} $cy'
      'C${cx + r} ${cy + b * k} ${cx + r * k} ${cy + b} $cx ${cy + b}'
      'C${cx - r * k} ${cy + b} ${cx - r} ${cy + b * k} ${cx - r} ${cy}Z';
}

final Map<String, Path> _cache = {};

Path svgPath(String d) => _cache.putIfAbsent(d, () {
  final proxy = _Proxy();
  writeSvgPathDataToPath(d, proxy);
  return proxy.path;
});

class _Proxy extends PathProxy {
  final Path path = Path();
  @override
  void close() => path.close();
  @override
  void cubicTo(double a, double b, double c, double d, double e, double f) =>
      path.cubicTo(a, b, c, d, e, f);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}

class ArtPainter extends CustomPainter {
  const ArtPainter(this.art, {this.lineColor = ink});
  final Art art;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / Art.grid, size.height / Art.grid);
    art.paint(canvas, lineColor: lineColor);
  }

  @override
  bool shouldRepaint(ArtPainter old) =>
      old.art != art || old.lineColor != lineColor;
}

class ArtIcon extends StatelessWidget {
  const ArtIcon(this.art, {super.key, this.size = 28});
  final Art art;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: ArtPainter(art));
}
