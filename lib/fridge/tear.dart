import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/look.dart';
import 'hanging.dart';
import 'magnets.dart';
import 'paper.dart';
import 'receipt.dart';

/// The state of one big receipt being read, torn and dropped.
class TearState extends ChangeNotifier {
  TearState(this.sheet, double scale, {required this.plastic, required this.initial})
    : body = sheet.bakeBody(scale),
      stub = sheet.text.hasStub ? sheet.bakeStub(scale) : null;

  final ReceiptSheet sheet;
  final Plastic plastic;
  final String initial;
  final Baked body;
  final Baked? stub;

  late final Hanging hang = Hanging(
    pin: Offset.zero,
    arm: sheet.height * .55,
    grip: 500,
  );

  /// How much of the perforation has gone, 0 to 1.
  double tear = 0;
  double _pulled = 0;
  double pull = 0;

  /// Set once the stub is off. Then it just falls.
  bool ripped = false;
  Offset stubAt = Offset.zero;
  Offset _stubSpeed = Offset.zero;
  double stubTurn = 0;
  double _stubSpin = 0;
  double fallen = 0;

  /// Holes in the perforation, for one haptic tick each.
  int get holes => (sheet.width / 7.5).floor();
  int get holesTorn => (tear * holes).floor();

  static const double _fullPull = 190;

  /// [by] is how far the finger moved. Paper does not heal, so the tear only
  /// ever grows. Returns true when the last hole goes.
  bool drag(Offset by) {
    if (ripped || stub == null) return false;
    _pulled += by.dy + by.dx.abs() * .25;
    pull = (pull + by.dy / 120).clamp(0, 1);
    final wanted = (_pulled / _fullPull).clamp(0.0, 1.0);
    // It resists at first, then runs.
    final next = wanted < .12 ? wanted * .4 : .048 + (wanted - .12) / .88 * .952;
    if (next > tear) tear = next;
    hang.rest = -.035 * tear;
    notifyListeners();
    if (tear >= .985) {
      rip(Offset(-30, 160 + by.dy * 14));
      return true;
    }
    return false;
  }

  void letGo() => pull = 0;

  void rip(Offset speed) {
    tear = 1;
    ripped = true;
    _stubSpeed = Offset(speed.dx, speed.dy.clamp(60, 900).toDouble());
    _stubSpin = -1.5;
    // The half that stays springs back up.
    hang
      ..rest = 0
      ..spin += 1.6;
    notifyListeners();
  }

  /// Tears the whole line on its own, for the button.
  bool _auto = false;
  void tearForMe() {
    if (stub != null && !ripped) _auto = true;
  }

  bool get stubGone => ripped && fallen > 900;

  bool step(double dt) {
    var moving = hang.step(dt);
    if (_auto && !ripped) {
      _pulled += dt * (160 + _pulled * 3.2);
      drag(Offset(0, dt * 60));
      moving = true;
    }
    if (ripped && !stubGone) {
      final h = dt.clamp(0.0, .05);
      _stubSpeed += Offset(0, 2300 * h);
      // Paper does not drop like a stone: it planes from side to side.
      _stubSpeed = Offset(
        _stubSpeed.dx * (1 - h * 1.2) + math.sin(fallen / 70) * 260 * h,
        _stubSpeed.dy * (1 - h * 1.9),
      );
      _stubSpin += math.cos(fallen / 80) * 5 * h;
      stubAt += _stubSpeed * h;
      stubTurn += _stubSpin * h;
      fallen += _stubSpeed.dy * h;
      moving = true;
    }
    if (moving) notifyListeners();
    return moving;
  }

  @override
  void dispose() {
    body.dispose();
    stub?.dispose();
    super.dispose();
  }
}

/// Draws a [TearState] with the receipt's magnet at [pin].
class TearPainter extends CustomPainter {
  TearPainter(this.state, {required this.pin}) : super(repaint: state);
  final TearState state;
  final Offset pin;

  @override
  void paint(Canvas canvas, Size size) {
    final s = state.sheet;
    final w = s.width;
    final bodySize = Size(w, s.bodyHeight + 3);
    canvas.save();
    canvas.translate(pin.dx + state.hang.pin.dx, pin.dy + state.hang.pin.dy);
    canvas.rotate(state.hang.angle);
    final sheet = HangingSheet(
      size: bodySize,
      pin: s.pin,
      bend: state.hang.bend * .5,
      curl: state.stub == null || state.ripped ? .3 : 0,
      lift: .35,
    );
    final a = sheet.at(0, s.bodyHeight / bodySize.height);
    final b = sheet.at(1, s.bodyHeight / bodySize.height);
    final line = (b - a).direction;
    sheet.paintShadow(canvas);

    final stub = state.stub;
    if (stub != null && !state.stubGone) {
      final torn = TearingSheet(
        size: Size(w, s.stubHeight),
        tear: state.tear,
        pull: state.pull,
      );
      canvas.save();
      canvas.translate(a.dx, a.dy);
      canvas.rotate(line);
      if (state.ripped) {
        final mid = Offset(w * .5, s.stubHeight * .6);
        canvas.translate(state.stubAt.dx + mid.dx, state.stubAt.dy + mid.dy);
        canvas.rotate(state.stubTurn);
        canvas.translate(-mid.dx, -mid.dy);
      }
      final outline = torn.outline();
      canvas.drawPath(
        outline.shift(Offset(4, 9 + state.tear * 8)),
        Paint()
          ..color = const Color(0x38161A3C)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 + state.tear * 5),
      );
      torn.paint(canvas, stub);
      canvas.restore();
    }
    sheet.paint(canvas, state.body);
    if (stub != null && !state.ripped) {
      // Where it is still one piece, hide the cut and show the holes.
      canvas.save();
      canvas.translate(a.dx, a.dy);
      canvas.rotate(line);
      canvas.drawRect(
        Rect.fromLTRB(state.tear * w + (state.tear > 0 ? 3 : 0), -5, w, 5),
        Paint()..color = const Color(0xFFF3F3F0),
      );
      s.paintPerforation(canvas, state.tear * w, w);
      canvas.restore();
    }
    paintButtonMagnet(canvas, Offset.zero, 21, state.plastic, state.initial);
    canvas.restore();
  }

  @override
  bool shouldRepaint(TearPainter old) => old.state != state || old.pin != pin;
}
