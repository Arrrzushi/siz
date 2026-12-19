import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../data/device_box.dart';
import '../door/dress.dart' show DressItem, doorFullWords;
import '../engine/money.dart';
import '../models/models.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../theme/words.dart';
import '../widgets/controls.dart';
import 'door_paint.dart';
import 'door_world.dart';
import 'hanging.dart';
import 'interior.dart';
import '../platform/haptics.dart';
import '../platform/sounds.dart';
import 'darkroom.dart';

/// Lets the rest of the app open and shut the door.
class FridgeController extends ChangeNotifier {
  bool _open = false;
  bool get open => _open;
  set open(bool v) {
    if (v == _open) return;
    _open = v;
    notifyListeners();
  }

  /// How much of the door can be seen above whatever covers its foot.
  double _landing = 1;
  double get landing => _landing;
  set landing(double v) {
    if (v == _landing) return;
    _landing = v;
    notifyListeners();
  }
}

/// The whole appliance: the door with everything on it, the hinge, and what
/// is inside.
class FridgeView extends StatefulWidget {
  const FridgeView({
    super.key,
    required this.store,
    required this.controller,
    required this.onBill,
    required this.onNote,
    required this.onClip,
    required this.onShoppingBill,
    required this.onSticky,
    required this.onPhoto,
    required this.onSlip,
    required this.onMonth,
  });

  final FlatStore store;
  final FridgeController controller;
  final void Function(Bill) onBill;
  final VoidCallback onNote;
  final VoidCallback onClip;
  final VoidCallback onShoppingBill;
  final void Function(Pin) onSticky;
  final void Function(Photo) onPhoto;
  final void Function(Repeat) onSlip;
  final void Function(DateTime) onMonth;

  @override
  State<FridgeView> createState() => _FridgeViewState();
}

class _FridgeViewState extends State<FridgeView>
    with SingleTickerProviderStateMixin {
  /// How far the door swings. Short of a right angle, so its edge stays in
  /// view as something to push shut.
  static const double _wide = 1.345;

  late final DoorWorld _world = DoorWorld(
    onClack: () {
      Haptics.medium();
      Sounds.play(Sound.clack, level: .55 + math.Random().nextDouble() * .25);
    },
  );
  late Darkroom _darkroom = Darkroom.of(_store.device);
  late final Ticker _ticker;
  final Spring _door = Spring(0, stiffness: 62, damping: 12.5);
  final ValueNotifier<double> _swing = ValueNotifier(0);
  final ValueNotifier<double> _light = ValueNotifier(0);
  final FocusNode _focus = FocusNode(debugLabel: 'fridge door');

  Duration _last = Duration.zero;
  double _bulb = 0;
  bool _reduced = false;

  final Map<int, _Hand> _hands = {};
  _Pull? _pull;

  FlatStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _store.addListener(_sync);
    widget.controller.addListener(_follow);
    _world.landing = widget.controller.landing;
    _darkroom.addListener(_sync);
    _focus.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(FridgeView old) {
    super.didUpdateWidget(old);
    if (old.store != widget.store) {
      old.store.removeListener(_sync);
      widget.store.addListener(_sync);
      _darkroom.removeListener(_sync);
      _darkroom = Darkroom.of(_store.device)..addListener(_sync);
    }
    if (old.controller != widget.controller) {
      old.controller.removeListener(_follow);
      widget.controller.addListener(_follow);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    _world.still = _reduced;
    if (_reduced) _world.settleAll();
  }

  @override
  void dispose() {
    _store.removeListener(_sync);
    _darkroom.removeListener(_sync);
    widget.controller.removeListener(_follow);
    _ticker.dispose();
    _focus.dispose();
    _world.dispose();
    _swing.dispose();
    _light.dispose();
    super.dispose();
  }

  void _sync() {
    if (!_store.hasFlat) return;
    _fill();
    _wake();
  }

  void _fill() {
    final month = _store.unreadMonth;
    _world.sync(
      _store.data,
      me: _store.me,
      now: _store.now,
      spots: _store.spots,
      extras: DoorExtras(
        prints: _store.prints,
        slips: _store.slips,
        develop: (p) => _darkroom[p],
        month: month == null
            ? null
            : (
                monthTitle(month.month, month.month),
                formatMoney(month.total, _store.currency, receipt: true),
              ),
      ),
    );
  }

  void _wake() {
    if (!_ticker.isActive && mounted) {
      _last = Duration.zero;
      unawaited(_ticker.start());
    }
  }

  void _tick(Duration now) {
    final dt = _last == Duration.zero
        ? 1 / 60
        : (now - _last).inMicroseconds / 1e6;
    _last = now;
    var moving = false;

    if (_pull == null) {
      if (_door.step(dt)) moving = true;
      if (_door.value < 0) {
        // The seal: it hits the frame and stays.
        if (_door.speed.abs() > .5) {
          Haptics.medium();
          Sounds.play(Sound.shut, level: (_door.speed.abs() / 6).clamp(.25, 1));
        }
        _door.speed *= -.12;
        _door.value = 0;
      }
    } else {
      final before = _door.value;
      _door.value += (_pull!.want - before) * (1 - math.exp(-dt * 26));
      _door.speed = (_door.value - before) / math.max(dt, .001);
      moving = true;
    }
    _swing.value = _door.value;
    if (_door.speed.abs() > .05 && !_reduced) _world.swing(_door.speed * _wide, dt);

    // The bulb flickers once as the switch in the frame lets go.
    final on = _door.value > .06;
    if (on && _bulb < 1) {
      _bulb = _reduced ? 1 : math.min(1, _bulb + dt * 2.6);
      moving = true;
    } else if (!on && _bulb > 0) {
      _bulb = 0;
      moving = true;
    }
    _light.value = _bulb <= .3
        ? _bulb * 2.2
        : _bulb < .42
        ? .18
        : Curves.easeOut.transform((_bulb - .42) / .58) * .82 + .18;

    if (_world.step(dt)) moving = true;
    if (!moving && _hands.isEmpty) _ticker.stop();
  }

  // Door ---------------------------------------------------------------------

  void _follow() {
    _world.landing = widget.controller.landing;
    final to = widget.controller.open ? 1.0 : 0.0;
    if (_door.target == to) return;
    _door.target = to;
    if (to == 1 && _door.value < .05) _pop();
    if (_reduced) {
      _door.jump(to);
      _swing.value = to;
    }
    _wake();
    setState(() {});
  }

  void _pop() {
    Haptics.medium();
    Sounds.play(Sound.pop);
  }

  void _setOpen(bool open) {
    if (open && _door.value < .05) _pop();
    _door.target = open ? 1 : 0;
    widget.controller.open = open;
    if (_reduced) {
      _door.jump(open ? 1 : 0);
      _swing.value = _door.value;
    }
    _wake();
    setState(() {});
  }

  // Hands --------------------------------------------------------------------

  void _downOn(PointerDownEvent e, Size door) {
    final p = e.localPosition;
    final onHandle = handleRect(door).inflate(14).contains(p);
    final hit = _world.hit(p);
    if (_door.value > .4 || (onHandle && hit?.kind != DoorKind.bill) || hit?.kind == DoorKind.tag) {
      _pull = _Pull(e.pointer, e.position.dx, _door.value, door.width);
      _wake();
      return;
    }
    if (hit == null) return;
    _hands[e.pointer] = _Hand(hit, p, hit.body.target - p);
    // It lifts as soon as you touch it, before you have moved.
    hit.body.grab();
    _world.touch();
    _wake();
  }

  void _moveOn(PointerMoveEvent e) {
    final pull = _pull;
    if (pull != null && pull.pointer == e.pointer) {
      pull.track(e);
      if (pull.popped) _pop();
      return;
    }
    final hand = _hands[e.pointer];
    if (hand == null) return;
    hand.speed.addPosition(e.timeStamp, e.localPosition);
    if (!hand.dragging) {
      if ((e.localPosition - hand.from).distance < 7) return;
      hand.dragging = true;
      _world.grab(hand.item);
      Haptics.tick();
      Sounds.play(Sound.paper, level: .8);
    }
    _world.dragTo(hand.item, e.localPosition + hand.offset);
    if (_reduced) {
      hand.item.body.pin = hand.item.body.target;
      _world.touch();
    }
    _wake();
  }

  void _upOn(PointerEvent e) {
    final pull = _pull;
    if (pull != null && pull.pointer == e.pointer) {
      _pull = null;
      final speed = _door.speed;
      if (!pull.moved) {
        _setOpen(_door.value < .5);
      } else if (speed.abs() > 1.2) {
        _setOpen(speed > 0);
      } else {
        _setOpen(_door.value > .35);
      }
      return;
    }
    final hand = _hands.remove(e.pointer);
    if (hand == null) return;
    if (hand.dragging) {
      _world.drop(hand.item, hand.speed.getVelocity().pixelsPerSecond);
      unawaited(_store.place([_world.spotOf(hand.item)]));
    } else {
      hand.item.body.release(Offset.zero, (p) => hand.item.body.target);
      if (e is PointerUpEvent) _activate(hand.item);
    }
    _wake();
  }

  void _activate(DoorItem item) {
    switch (item.kind) {
      case DoorKind.bill:
        final id = item.bill!.id;
        final bill = _store.data.bills.where((b) => b.id == id).firstOrNull;
        if (bill != null) widget.onBill(bill);
      case DoorKind.note:
        widget.onNote();
      case DoorKind.clip:
        widget.onClip();
      case DoorKind.tag:
        _setOpen(true);
      case DoorKind.chore:
        Haptics.light();
        _flip(item.chore!);
      case DoorKind.slip:
        widget.onSlip(item.slip!);
      case DoorKind.month:
        final month = _store.unreadMonth;
        if (month != null) widget.onMonth(month.month);
      case DoorKind.sticky:
        widget.onSticky(item.sticky!);
      case DoorKind.photo:
        widget.onPhoto(item.photo!);
      case DoorKind.sticker:
      case DoorKind.loose:
        item.body.spin += item.body.angle > 0 ? -2.4 : 2.4;
        _offerPeel(item);
      case DoorKind.letter:
        item.body.spin += item.body.angle > 0 ? -3.4 : 3.4;
    }
    _wake();
  }

  final GlobalKey _face = GlobalKey(debugLabel: 'door face');

  /// Something from the tin, let go of over the door.
  void _dressed(DressItem d, Offset global, Size size) {
    final box = _face.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    if (_store.doorIsFull) return say(context, doorFullWords);
    final at = box.globalToLocal(global);
    final pin = _store.newPin(d.kind, text: d.text, art: d.art, tint: d.tint);
    final id = 'pin_${pin.id}';
    _world.carried.add(id);
    unawaited(
      _store.savePins(
        [pin],
        at: [
          Spot(
            id: id,
            x: (at.dx / size.width).clamp(0, 1),
            y: (at.dy / size.height).clamp(0, 1),
            tilt: (math.Random().nextDouble() - .5) * .3,
            z: _world.topZ + 1,
          ),
        ],
      ),
    );
  }

  void _offerPeel(DoorItem item) {
    final pin = item.sticky!;
    say(
      context,
      pin.kind == PinKind.letter ? 'Letter magnet ${pin.text}.' : item.label,
      action: pin.kind == PinKind.letter ? 'Take it off' : 'Peel it off',
      onAction: () async {
        final undo = await _store.removePin(pin);
        if (mounted) say(context, 'Gone.', action: 'Undo', onAction: () => unawaited(undo()));
      },
    );
  }

  void _flip(Chore chore) {
    final now = _store.data.chores.where((c) => c.id == chore.id).firstOrNull;
    if (now == null) return;
    unawaited(_store.flipChore(now));
    if (now.isDone) return;
    final who = _store.flat.mate(now.turn);
    final mine = now.turn == _store.me;
    say(
      context,
      mine
          ? '${now.name} done by you.'
          : '${now.name} done by ${who.name}.',
      action: mine ? 'Undo' : 'It was me',
      onAction: () {
        final later =
            _store.data.chores.where((c) => c.id == chore.id).firstOrNull;
        if (later == null) return;
        unawaited(_store.flipChore(later, by: mine ? null : _store.me));
      },
    );
  }

  // Keyboard -----------------------------------------------------------------

  void _focusChanged() {
    final show = _focus.hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final list = _world.ordered.where((i) => i.kind != DoorKind.letter).toList();
    _world.focused = show && list.isNotEmpty ? (_world.focused ?? list.first.id) : null;
    _world.touch();
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent || _door.target > .5) return KeyEventResult.ignored;
    final list = _world.ordered;
    if (list.isEmpty) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final at = list.indexWhere((i) => i.id == _world.focused);
    final way = switch (k) {
      LogicalKeyboardKey.arrowRight => const Offset(1, 0),
      LogicalKeyboardKey.arrowLeft => const Offset(-1, 0),
      LogicalKeyboardKey.arrowDown => const Offset(0, 1),
      LogicalKeyboardKey.arrowUp => const Offset(0, -1),
      _ => null,
    };
    if (way != null) {
      if (HardwareKeyboard.instance.isShiftPressed && at >= 0) {
        // Shift and arrows carry the magnet, for anyone not using a pointer.
        final item = list[at];
        if (item.kind == DoorKind.tag) return KeyEventResult.handled;
        _world.dragTo(item, item.body.target + way * 24);
        if (_reduced) item.body.settle();
        unawaited(_store.place([_world.spotOf(item)]));
      } else {
        final next = (at + (way.dx + way.dy > 0 ? 1 : -1)) % list.length;
        _world.focused = list[next].id;
        _world.touch();
      }
      _wake();
      return KeyEventResult.handled;
    }
    if ((k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space) && at >= 0) {
      if (e is KeyDownEvent) _activate(list[at]);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // Building -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final enamel = Enamel.of(_store.flat.enamel);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final text = MediaQuery.textScalerOf(context).scale(16) / 16;
        if (_world.resize(size, MediaQuery.devicePixelRatioOf(context), text)) {
          _fill();
          // From here on, anything new is put up by hand.
          _world.dropNew = true;
        }
        final open = _door.target > .5;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(doorRadius),
                child: ExcludeFocus(
                  excluding: !open,
                  child: ExcludeSemantics(
                    excluding: !open,
                    child: ValueListenableBuilder(
                      valueListenable: _light,
                      builder: (context, light, _) => ListenableBuilder(
                        listenable: _store,
                        builder: (context, _) => FridgeInterior(
                          items: _store.hasFlat ? _store.data.shopping : const [],
                          light: light,
                          leftInset: 34,
                          onToggle: (i) {
                            Haptics.light();
                            unawaited(_store.toggleBought(i));
                          },
                          onAdd: (n) => unawaited(_store.addShopping(n)),
                          onClear: _clearBought,
                          onAddBill: widget.onShoppingBill,
                          onClose: () => _setOpen(false),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _buildDoor(size, enamel, open),
          ],
        );
      },
    );
  }

  Future<void> _clearBought() async {
    final bought = _store.data.shopping.where((i) => i.bought).toList();
    final undo = await _store.removeShopping(bought);
    if (!mounted) return;
    say(
      context,
      'Cleared what is bought.',
      action: 'Undo',
      onAction: () => unawaited(undo()),
    );
  }

  /// Turns the door about its left edge, seen from in front of its middle and
  /// near the top, so it hardly rises over the banner as it comes round.
  Matrix4 _hinge(Size size, double turn) {
    final x = size.width / 2, y = size.height * .08;
    return Matrix4.translationValues(x, y, 0)
      ..multiply(Matrix4.identity()..setEntry(3, 2, .0011))
      ..translateByDouble(-x, -y, 0, 1)
      ..rotateY(turn);
  }

  Widget _buildDoor(Size size, Enamel enamel, bool open) {
    final face = RepaintBoundary(
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(child: CustomPaint(
                painter: DoorPainter(enamel, finish: Finish.of(_store.flat.finish)),
              )),
          ),
          Positioned.fill(
            child: ExcludeSemantics(
              excluding: open,
              child: CustomPaint(painter: DoorItemsPainter(_world, onTap: _activate)),
            ),
          ),
          Positioned.fromRect(
            rect: handleRect(size).inflate(8),
            child: ExcludeFocus(
              excluding: open,
              child: ExcludeSemantics(
                excluding: open,
                child: _HandleFocus(onOpen: () => _setOpen(true)),
              ),
            ),
          ),
        ],
      ),
    );
    return Positioned.fill(
      child: Focus(
        focusNode: _focus,
        canRequestFocus: !open,
        onKeyEvent: _key,
        child: ValueListenableBuilder(
          valueListenable: _swing,
          child: face,
          builder: (context, swing, child) {
            final turn = swing * _wide;
            final hinge = _hinge(size, turn);
            const thick = 17.0;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                if (swing > .002) ...[
                  // Shadow the door throws across the inside.
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(doorRadius),
                        child: CustomPaint(painter: _DoorShadow(swing, _light.value)),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    width: thick,
                    height: size.height,
                    child: Transform(
                      transform: hinge.clone()
                        ..translateByDouble(size.width, 0, 0, 1)
                        ..rotateY(-math.pi / 2),
                      child: IgnorePointer(
                        child: CustomPaint(painter: _DoorEdge(enamel, _light.value)),
                      ),
                    ),
                  ),
                ],
                Positioned.fill(
                  child: Transform(
                    transform: hinge,
                    child: DragTarget<DressItem>(
                      key: _face,
                      onWillAcceptWithDetails: (_) => !open,
                      onAcceptWithDetails: (d) => _dressed(d.data, d.offset, size),
                      builder: (context, over, _) => Listener(
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: (e) => _downOn(e, size),
                        onPointerMove: _moveOn,
                        onPointerUp: _upOn,
                        onPointerCancel: _upOn,
                        child: MouseRegion(
                          cursor: SystemMouseCursors.grab,
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
                if (swing > .5)
                  // A finger-sized strip over the door's edge to push it shut.
                  Positioned(
                    left: -6,
                    top: 70,
                    bottom: 140,
                    width: 44,
                    child: Semantics(
                      button: true,
                      label: 'Push the door shut',
                      onTap: () => _setOpen(false),
                      child: Listener(
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: (e) {
                          _pull = _Pull(e.pointer, e.position.dx, _door.value, size.width);
                          _wake();
                        },
                        onPointerMove: _moveOn,
                        onPointerUp: _upOn,
                        onPointerCancel: _upOn,
                        child: const MouseRegion(cursor: SystemMouseCursors.grab),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Hand {
  _Hand(this.item, this.from, this.offset);
  final DoorItem item;
  final Offset from;

  /// From the finger to the magnet, so nothing jumps when picked up.
  final Offset offset;
  final VelocityTracker speed = VelocityTracker.withKind(PointerDeviceKind.touch);
  bool dragging = false;
}

/// A hand on the handle.
class _Pull {
  _Pull(this.pointer, this.startX, this.startValue, double width)
    : want = startValue,
      _reach = width * .95;
  final int pointer;
  final double startX;
  final double startValue;
  final double _reach;
  double want;
  bool moved = false;
  bool _stuck = true;

  /// True once, as the rubber seal gives way.
  bool popped = false;

  void track(PointerMoveEvent e) {
    popped = false;
    final d = (startX - e.position.dx) / _reach;
    if (d.abs() > .015) moved = true;
    var v = startValue + d;
    if (startValue < .05) {
      // Magnetic gasket: a centimetre of nothing much, then it lets go.
      if (v < .09) {
        v *= .22;
      } else if (_stuck) {
        _stuck = false;
        popped = true;
      }
    }
    want = v.clamp(0.0, 1.04);
  }
}

/// Keyboard and screen reader access to the handle. Pointers go to the door.
class _HandleFocus extends StatefulWidget {
  const _HandleFocus({required this.onOpen});
  final VoidCallback onOpen;

  @override
  State<_HandleFocus> createState() => _HandleFocusState();
}

class _HandleFocusState extends State<_HandleFocus> {
  bool _ring = false;

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
    onShowFocusHighlight: (v) => setState(() => _ring = v),
    actions: {
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) {
          widget.onOpen();
          return null;
        },
      ),
    },
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: _ring ? Border.all(color: biro, width: 3) : null,
        ),
      ),
    ),
  );
}

/// The latch side of the open door: steel, then the white rubber seal.
class _DoorEdge extends CustomPainter {
  const _DoorEdge(this.enamel, this.light);
  final Enamel enamel;
  final double light;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final shape = RRect.fromRectAndRadius(r.deflate(0), const Radius.circular(3));
    canvas.save();
    canvas.clipRRect(shape);
    canvas.drawRect(
      r,
      Paint()
        ..shader = ui.Gradient.linear(r.centerLeft, r.centerRight, [
          enamel.deep,
          enamel.base,
          enamel.deep,
          const Color(0xFFF2F5F7),
          const Color(0xFFCAD3DB),
          const Color(0xFFFFFFFF),
        ], const [0, .3, .56, .6, .78, 1]),
    );
    canvas.drawRect(
      r,
      Paint()..color = Color.fromRGBO(20, 26, 60, .3 * (1 - light)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DoorEdge old) => old.light != light || old.enamel != enamel;
}

class _DoorShadow extends CustomPainter {
  const _DoorShadow(this.swing, this.light);
  final double swing;
  final double light;

  @override
  void paint(Canvas canvas, Size size) {
    final reach = size.width * (math.cos(swing * 1.345) * .9 + .16);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(reach + 60, 0),
          [
            Color.fromRGBO(18, 26, 58, .42 - .22 * swing.clamp(0, 1)),
            Color.fromRGBO(18, 26, 58, .3 - .2 * swing.clamp(0, 1)),
            const Color(0x00121A3A),
          ],
          [0, (reach / (reach + 60)) * .9, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_DoorShadow old) => old.swing != swing || old.light != light;
}
