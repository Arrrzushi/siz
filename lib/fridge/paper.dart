import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// A drawing baked to pixels, with [pad] clear pixels all round so that mesh
/// edges are smoothed by the texture instead of being cut hard.
class Baked {
  Baked._(this.image, this.size, this.scale);

  static const double pad = 3;

  factory Baked.draw(Size size, double scale, void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(scale)
      ..translate(pad, pad);
    draw(canvas);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      ((size.width + pad * 2) * scale).ceil(),
      ((size.height + pad * 2) * scale).ceil(),
    );
    picture.dispose();
    return Baked._(image, size, scale);
  }

  final ui.Image image;
  final Size size;
  final double scale;

  /// Draws it flat with its top left corner at the origin.
  void paintFlat(Canvas canvas, {double opacity = 1}) {
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      const Offset(-pad, -pad) &
          Size(image.width / scale, image.height / scale),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0, 1)),
    );
  }

  late final ui.ImageShader _shader = ui.ImageShader(
    image,
    TileMode.clamp,
    TileMode.clamp,
    Matrix4.identity().storage,
    filterQuality: FilterQuality.medium,
  );

  void dispose() {
    _shader.dispose();
    image.dispose();
  }
}

/// A sheet held at one point, bent by [bend] and curling off the door at the
/// bottom by [curl]. Local origin is the pin.
class HangingSheet {
  HangingSheet({
    required this.size,
    required this.pin,
    required this.bend,
    required this.curl,
    required this.lift,
  }) {
    _solve();
  }

  static const int _rows = 20;

  /// Radians the lip turns towards you at full curl.
  static const double _maxRoll = 0.82;

  final Size size;
  final Offset pin;
  final double bend;
  final double curl;
  final double lift;

  final List<Offset> _left = [];
  final List<Offset> _right = [];
  final List<double> _v = [];
  final List<double> _shade = [];
  final List<double> _height = [];

  void _solve() {
    const pad = Baked.pad;
    final hang = size.height - pin.dy;
    var at = Offset.zero;
    var away = 0.0;
    var last = 0.0;
    final top = -pin.dy - pad;
    final bottom = hang + pad;
    for (var i = 0; i <= _rows; i++) {
      // More rows near the bottom, where the paper is bent the most.
      final t = math.pow(i / _rows, 0.8).toDouble();
      final s = top + (bottom - top) * t;
      final f = (s / hang).clamp(0.0, 1.0);
      final turn = bend * math.pow(f, 1.4);
      final roll = curl * math.pow(((f - 0.58) / 0.42).clamp(0.0, 1.0), 1.5) * _maxRoll;
      if (i == 0) {
        at = Offset(0, s);
      } else {
        final ds = s - last;
        at += Offset(-math.sin(turn), math.cos(turn)) * (ds * math.cos(roll));
        away += ds * math.sin(roll);
      }
      last = s;
      final grow = 1 + away / 340;
      final across = Offset(math.cos(turn), math.sin(turn)) * grow;
      _left.add(at - across * (pin.dx + pad));
      _right.add(at + across * (size.width - pin.dx + pad));
      _v.add((s + pin.dy + pad));
      _height.add(away);
      // Light comes from the ceiling. Paper rolling out of the door first
      // turns into its own shade, then its lip catches the light.
      final dip = math.exp(-math.pow((roll - 0.2) / 0.16, 2)) * 0.075 * math.min(1, curl * 2);
      final lip = (roll / _maxRoll) * 0.05;
      _shade.add((0.965 - dip + lip - bend.abs() * 0.05 * f).clamp(0.0, 1.0));
    }
  }

  /// Where a point `along` the sheet (0 top, 1 bottom) and `across` it
  /// (0 left, 1 right) has ended up.
  Offset at(double across, double along) {
    final y = along * size.height + Baked.pad;
    var i = 1;
    while (i < _rows && _v[i] < y) {
      i++;
    }
    final t = ((y - _v[i - 1]) / (_v[i] - _v[i - 1])).clamp(0.0, 1.0);
    final l = Offset.lerp(_left[i - 1], _left[i], t)!;
    final r = Offset.lerp(_right[i - 1], _right[i], t)!;
    final inset = Baked.pad / (size.width + Baked.pad * 2);
    return Offset.lerp(l, r, inset + across * (1 - inset * 2))!;
  }

  /// How far the sheet stands off the door, `along` it.
  double _awayAt(double along) {
    final y = along * size.height + Baked.pad;
    var i = 1;
    while (i < _rows && _v[i] < y) {
      i++;
    }
    final t = ((y - _v[i - 1]) / (_v[i] - _v[i - 1])).clamp(0.0, 1.0);
    return _height[i - 1] + (_height[i] - _height[i - 1]) * t;
  }

  void paintShadow(Canvas canvas, {double strength = 1}) {
    Path outline(double base, double perAway) {
      final path = Path();
      // The paper's own edge, not the clear margin it was baked with.
      const steps = 16;
      for (var k = 0; k <= steps * 2 + 1; k++) {
        final right = k > steps;
        final t = (right ? steps * 2 + 1 - k : k) / steps;
        final away = _awayAt(t);
        final p = at(right ? 1 : 0, t) +
            Offset(base * 0.45 + away * perAway * 0.5, base + away * perAway);
        k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      return path..close();
    }

    final up = lift.clamp(0.0, 1.2);
    canvas.drawPath(
      outline(1.2 + up * 5, 0.5),
      Paint()
        ..color = Color.fromRGBO(22, 26, 60, 0.26 * strength)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1.6 + up * 4),
    );
    canvas.drawPath(
      outline(5 + up * 20, .9),
      Paint()
        ..color = Color.fromRGBO(22, 26, 60, (0.15 - up * 0.02) * strength)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 9 + up * 9),
    );
  }

  void paint(Canvas canvas, Baked art) {
    const cols = 3;
    final n = (_rows + 1) * (cols + 1);
    final positions = Float32List(n * 2);
    final coords = Float32List(n * 2);
    final colors = Int32List(n);
    final indices = Uint16List(_rows * cols * 6);
    final w = size.width + Baked.pad * 2;
    var k = 0;
    for (var i = 0; i <= _rows; i++) {
      for (var j = 0; j <= cols; j++) {
        final u = j / cols;
        final p = Offset.lerp(_left[i], _right[i], u)!;
        positions[k * 2] = p.dx;
        positions[k * 2 + 1] = p.dy;
        coords[k * 2] = u * w * art.scale;
        coords[k * 2 + 1] = _v[i] * art.scale;
        final g = (_shade[i] * 255).round();
        colors[k] = 0xFF000000 | g << 16 | g << 8 | math.min(255, g + 2);
        k++;
      }
    }
    _fillIndices(indices, _rows, cols);
    paintMesh(canvas, art, positions, coords, colors, indices);
  }
}

void _fillIndices(Uint16List out, int rows, int cols) {
  var q = 0;
  for (var i = 0; i < rows; i++) {
    for (var j = 0; j < cols; j++) {
      final a = i * (cols + 1) + j;
      final b = a + 1, c = a + cols + 1, d = c + 1;
      out[q++] = a;
      out[q++] = b;
      out[q++] = c;
      out[q++] = b;
      out[q++] = d;
      out[q++] = c;
    }
  }
}

void paintMesh(
  Canvas canvas,
  Baked art,
  Float32List positions,
  Float32List coords,
  Int32List colors,
  Uint16List indices,
) {
  final vertices = ui.Vertices.raw(
    ui.VertexMode.triangles,
    positions,
    textureCoordinates: coords,
    colors: colors,
    indices: indices,
  );
  canvas.drawVertices(
    vertices,
    BlendMode.modulate,
    Paint()
      ..shader = art._shader
      ..filterQuality = FilterQuality.medium,
  );
  vertices.dispose();
}

/// The stub half of a receipt while it is being torn off.
///
/// [tear] runs from 0 to 1 across the perforation, from the left. Behind the
/// tear the paper is free: it drops, swings round the last joined hole and
/// rolls towards you. Ahead of it the paper has not moved at all.
class TearingSheet {
  TearingSheet({required this.size, required this.tear, required this.pull});
  final Size size;
  final double tear;

  /// How far the finger has dragged the loose corner, for a little stretch.
  final double pull;

  static const int cols = 22;
  static const int rows = 6;

  Offset _bend(double x, double y) {
    final tip = tear * size.width;
    final behind = tip - x;
    if (behind <= 0) {
      // Still joined, but the hinge drags the paper just ahead of the tear.
      return Offset(x, y);
    }
    final f = (behind / size.width).clamp(0.0, 1.0);
    final turn = -(0.16 + 0.75 * tear) * math.pow(f, 0.85) - pull * f * 0.12;
    final c = math.cos(turn), s = math.sin(turn);
    final dx = x - tip;
    return Offset(tip + dx * c - y * s * 0.55, dx * s + y * (1 - f * 0.05));
  }

  void paint(Canvas canvas, Baked art) {
    final n = (rows + 1) * (cols + 1);
    final positions = Float32List(n * 2);
    final coords = Float32List(n * 2);
    final colors = Int32List(n);
    final indices = Uint16List(rows * cols * 6);
    final w = size.width + Baked.pad * 2;
    final h = size.height + Baked.pad * 2;
    final tip = tear * size.width;
    var k = 0;
    for (var i = 0; i <= rows; i++) {
      for (var j = 0; j <= cols; j++) {
        final x = j / cols * w, y = i / rows * h;
        final p = _bend(x - Baked.pad, y - Baked.pad);
        positions[k * 2] = p.dx;
        positions[k * 2 + 1] = p.dy;
        coords[k * 2] = x * art.scale;
        coords[k * 2 + 1] = y * art.scale;
        // A crease of shade right behind the tear, light on the loose end.
        final behind = (tip - (x - Baked.pad)) / size.width;
        var light = 0.965;
        if (behind > 0 && tear > 0 && tear < 1) {
          light = 0.965 - 0.13 * math.exp(-math.pow((behind - 0.08) / 0.1, 2)) + 0.03 * behind;
        }
        final g = (light.clamp(0.0, 1.0) * 255).round();
        colors[k] = 0xFF000000 | g << 16 | g << 8 | g;
        k++;
      }
    }
    _fillIndices(indices, rows, cols);
    paintMesh(canvas, art, positions, coords, colors, indices);
  }

  Path outline() {
    final path = Path();
    for (var j = 0; j <= cols; j++) {
      final p = _bend(j / cols * size.width, 0);
      j == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    for (var j = cols; j >= 0; j--) {
      final p = _bend(j / cols * size.width, size.height);
      path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }
}
