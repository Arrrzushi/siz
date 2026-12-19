import 'dart:math' as math;
import 'dart:ui';

/// The picture on the sample flat's door. The flat is made up, so its holiday
/// photo is a painting, not a photograph of anybody.
Image drawPostcard(int width, int height) {
  final recorder = PictureRecorder();
  final c = Canvas(recorder);
  final w = width.toDouble(), h = height.toDouble();
  final r = Rect.fromLTWH(0, 0, w, h);
  c.drawRect(
    r,
    Paint()
      ..shader = Gradient.linear(Offset.zero, Offset(0, h * .62), const [
        Color(0xFF3E6FB5), Color(0xFF8FB9DC), Color(0xFFFBD9A6), Color(0xFFF6A66F),
      ], const [0, .42, .8, 1]),
  );
  // Sun, low over the water.
  final sun = Offset(w * .66, h * .5);
  c.drawCircle(
    sun,
    w * .3,
    Paint()
      ..shader = Gradient.radial(sun, w * .3, const [Color(0x99FFF3CF), Color(0x00FFE7B0)]),
  );
  c.drawCircle(sun, w * .062, Paint()..color = const Color(0xFFFFF6DC));
  // Headland.
  c.drawPath(
    Path()
      ..moveTo(0, h * .46)
      ..quadraticBezierTo(w * .16, h * .4, w * .28, h * .5)
      ..quadraticBezierTo(w * .36, h * .55, w * .44, h * .56)
      ..lineTo(0, h * .58)
      ..close(),
    Paint()..color = const Color(0xFF4F6B86),
  );
  final sea = Rect.fromLTRB(0, h * .555, w, h * .84);
  c.drawRect(
    sea,
    Paint()
      ..shader = Gradient.linear(sea.topCenter, sea.bottomCenter, const [
        Color(0xFFE9A97E), Color(0xFF4F9AA8), Color(0xFF2C7F93),
      ], const [0, .22, 1]),
  );
  final rand = math.Random(4);
  for (var i = 0; i < 46; i++) {
    final t = rand.nextDouble();
    final y = sea.top + 4 + t * sea.height * .86;
    final near = (rand.nextDouble() - .5) * w * (.12 + t * .42);
    final long = w * (.02 + t * .06);
    c.drawLine(
      Offset(sun.dx + near - long, y),
      Offset(sun.dx + near + long, y),
      Paint()
        ..color = Color.fromRGBO(255, 240, 205, .75 - t * .5)
        ..strokeWidth = h * (.003 + t * .005)
        ..strokeCap = StrokeCap.round,
    );
  }
  // Sand with a wash of foam.
  final shore = Path()
    ..moveTo(0, h * .79)
    ..quadraticBezierTo(w * .3, h * .86, w * .58, h * .8)
    ..quadraticBezierTo(w * .82, h * .755, w, h * .8)
    ..lineTo(w, h)
    ..lineTo(0, h)
    ..close();
  c.drawPath(shore.shift(Offset(0, -h * .018)), Paint()..color = const Color(0xE6FFFFFF));
  c.drawPath(shore, Paint()..color = const Color(0xFFE8C08C));
  c.drawPath(shore.shift(Offset(0, h * .05)), Paint()..color = const Color(0xFFF1D0A0));
  // Two palms leaning in from the left.
  for (final (x, top, lean, big) in [(.1, .2, .13, 1.0), (.02, .34, .1, .78)]) {
    final foot = Offset(w * x, h * .9), head = Offset(w * (x + lean), h * top);
    c.drawPath(
      Path()
        ..moveTo(foot.dx - w * .014, foot.dy)
        ..quadraticBezierTo(foot.dx, h * (top + .3), head.dx - w * .004, head.dy)
        ..lineTo(head.dx + w * .008, head.dy)
        ..quadraticBezierTo(foot.dx + w * .03, h * (top + .32), foot.dx + w * .018, foot.dy)
        ..close(),
      Paint()..color = const Color(0xFF4A3B36),
    );
    for (final a in const [-2.9, -2.35, -1.75, -1.1, -.5, .05, .5]) {
      final tip = head + Offset(math.cos(a), math.sin(a) + .34) * (w * .17 * big);
      final mid = head + Offset(math.cos(a) * .55, math.sin(a) * .8 - .12) * (w * .15 * big);
      c.drawPath(
        Path()
          ..moveTo(head.dx, head.dy)
          ..quadraticBezierTo(mid.dx, mid.dy - h * .016, tip.dx, tip.dy)
          ..quadraticBezierTo(mid.dx, mid.dy + h * .038, head.dx, head.dy)
          ..close(),
        Paint()..color = const Color(0xFF2F5348),
      );
    }
  }
  // Four pairs of slippers, kicked off in a row.
  for (final (i, colour) in const [
    Color(0xFFDD3F28), Color(0xFF2C5FD3), Color(0xFFF7B719), Color(0xFF168355),
  ].indexed) {
    for (final k in const [0, 1]) {
      c.save();
      c.translate(w * (.5 + i * .115 + k * .036), h * (.915 + (i.isOdd ? .012 : 0)));
      c.rotate(.12 * (k == 0 ? -1 : 1) + i * .05);
      c.drawOval(
        Rect.fromCenter(center: Offset.zero, width: w * .027, height: h * .062),
        Paint()..color = colour,
      );
      c.drawPath(
        Path()
          ..moveTo(-w * .011, h * .002)
          ..lineTo(0, -h * .018)
          ..lineTo(w * .011, h * .002),
        Paint()
          ..color = const Color(0xFFFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * .005,
      );
      c.restore();
    }
  }
  final picture = recorder.endRecording();
  final image = picture.toImageSync(width, height);
  picture.dispose();
  return image;
}
