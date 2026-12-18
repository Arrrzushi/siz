import 'dart:math' as math;
import 'dart:ui';

/// The physics of one thing on the door.
///
/// Everything is a pendulum hung from its magnet. The magnet ([pin]) chases
/// the finger on a spring, and whatever hangs below it swings from the
/// magnet's real acceleration, so weight comes out of the maths rather than
/// out of a canned animation. Units are logical pixels, seconds and radians.
class Hanging {
  Hanging({
    required this.pin,
    required this.arm,
    this.rest = 0,
    this.stiffness = 0,
    this.grip = 560,
  }) : target = pin,
       angle = rest;

  static const double gravity = 2600;
  static const double _tick = 1 / 240;

  Offset pin;
  Offset target;
  Offset velocity = Offset.zero;

  /// Pin to centre of mass. Longer things swing slower.
  final double arm;

  /// The tilt friction holds it at once it is still.
  double rest;

  /// Extra torque back to [rest]. Zero for paper, high for flat magnets that
  /// grip with their whole back.
  final double stiffness;

  /// Spring between finger and magnet. Lower feels heavier.
  final double grip;

  double angle;
  double spin = 0;

  /// How far the free end lags behind the top, for drawing bent paper.
  double bend = 0;
  double _bendSpeed = 0;

  /// 0 on the steel, 1 held in the air. Dips below zero as the magnet bites.
  double lift = 0;
  double _liftSpeed = 0;

  bool held = false;
  bool _wasFlying = false;

  /// True for one [step] when the magnet snaps back onto the door.
  bool clacked = false;

  bool get isStill =>
      !held &&
      (pin - target).distanceSquared < 0.01 &&
      velocity.distanceSquared < 1 &&
      spin.abs() < 0.01 &&
      (angle - rest).abs() < 0.004 &&
      bend.abs() < 0.004 &&
      lift.abs() < 0.004 &&
      _liftSpeed.abs() < 0.02;

  void grab() {
    held = true;
    _wasFlying = true;
  }

  /// Lets go. A flick slides on a little before the magnet holds.
  void release(Offset flick, Offset Function(Offset) keepOnDoor) {
    held = false;
    final slide = Offset(
      flick.dx.clamp(-1800, 1800).toDouble(),
      flick.dy.clamp(-1800, 1800).toDouble(),
    );
    target = keepOnDoor(target + slide * 0.07);
  }

  /// Jumps to the resting pose. Used when motion is reduced.
  void settle() {
    pin = target;
    velocity = Offset.zero;
    angle = rest;
    spin = bend = _bendSpeed = lift = _liftSpeed = 0;
    _wasFlying = false;
  }

  /// Returns true while there is still something to draw.
  bool step(double dt) {
    clacked = false;
    // A dropped frame must not become an explosion.
    var left = dt.clamp(0.0, 0.05);
    while (left > 0) {
      _integrate(math.min(left, _tick));
      left -= _tick;
    }
    if (isStill) {
      settle();
      return false;
    }
    return true;
  }

  void _integrate(double h) {
    final damping = 2 * math.sqrt(grip) * (held ? 0.92 : 0.8);
    final pull = (target - pin) * grip - velocity * damping;
    velocity += pull * h;
    pin += velocity * h;

    final ax = pull.dx.clamp(-9000.0, 9000.0);
    final ay = pull.dy.clamp(-9000.0, 9000.0);
    // Gravity wants the paper straight down; friction lets it stop at `rest`.
    final lean = held ? angle : angle - rest;
    final turn =
        (ax * math.cos(angle) - (gravity - ay * 0.5) * math.sin(lean)) / arm -
        stiffness * (angle - rest) -
        spin * (held ? 2.4 : 3.4 + stiffness * 0.02);
    spin += turn * h;
    if (!held) {
      // Dry friction of paper sliding on enamel brings it to a real stop.
      final rub = 1.5 * h;
      spin = spin.abs() <= rub ? 0 : spin - rub * spin.sign;
      if (spin == 0 && (angle - rest).abs() < 0.02) angle += (rest - angle) * 0.06;
    }
    angle = (angle + spin * h).clamp(-1.45, 1.45);
    if (angle.abs() >= 1.45) spin *= -0.2;

    final whip = -turn.clamp(-160.0, 160.0) * 1.15;
    _bendSpeed += (whip - bend * 300 - _bendSpeed * 15) * h;
    bend = (bend + _bendSpeed * h).clamp(-0.75, 0.75);

    final up = held ? 1.0 : 0.0;
    _liftSpeed += ((up - lift) * 900 - _liftSpeed * (held ? 44 : 30)) * h;
    final before = lift;
    lift += _liftSpeed * h;
    if (!held && _wasFlying && before > 0.04 && lift <= 0.04) {
      clacked = true;
      _wasFlying = false;
      // The bite of the magnet jolts the paper.
      spin += (angle >= rest ? 1 : -1) * 0.35;
    }
  }

  /// A shove from the door itself swinging.
  void jolt(double acceleration) => spin += acceleration / arm;

  Offset toLocal(Offset point) {
    final d = point - pin;
    final c = math.cos(-angle), s = math.sin(-angle);
    return Offset(d.dx * c - d.dy * s, d.dx * s + d.dy * c);
  }
}

/// A single damped spring value, used for the door and for flips.
class Spring {
  Spring(this.value, {this.stiffness = 180, this.damping = 20})
    : target = value;
  double value;
  double target;
  double speed = 0;
  final double stiffness;
  final double damping;

  bool get isStill =>
      (value - target).abs() < 0.0008 && speed.abs() < 0.004;

  bool step(double dt) {
    var left = dt.clamp(0.0, 0.05);
    while (left > 0) {
      final h = math.min(left, Hanging._tick);
      speed += ((target - value) * stiffness - speed * damping) * h;
      value += speed * h;
      left -= Hanging._tick;
    }
    if (isStill) {
      value = target;
      speed = 0;
      return false;
    }
    return true;
  }

  void jump(double to) {
    value = target = to;
    speed = 0;
  }
}
