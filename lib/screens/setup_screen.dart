import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../data/sample_flat.dart';
import '../engine/money.dart';
import '../engine/upi.dart';
import '../fridge/art/glyphs.dart';
import '../fridge/door_paint.dart';
import '../fridge/door_world.dart';
import '../kitchen/wall.dart';
import '../models/models.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../widgets/big_cat.dart';
import '../widgets/controls.dart';
import 'enamel_picker.dart';
import 'join_page.dart';
import 'page.dart';
import '../platform/haptics.dart';

enum _Step { hello, door, people }

/// First run. The fridge is there from the start and you dress it as you go.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.store});
  final FlatStore store;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _Person {
  final name = TextEditingController();
  final upi = TextEditingController();
  void dispose() {
    name.dispose();
    upi.dispose();
  }
}

class _SetupScreenState extends State<SetupScreen> {
  _Step _step = _Step.hello;
  final _name = TextEditingController();
  Enamel _enamel = Enamel.pistachio;
  Currency _currency = Currency.inr;
  final List<_Person> _people = [_Person(), _Person()];
  bool _tried = false;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    for (final p in _people) {
      p.dispose();
    }
    super.dispose();
  }

  Future<void> _sample() => widget.store.openSample(
    sampleFlat(widget.store.now),
    me: sampleMe,
    prints: samplePrints(),
  );

  void _next() {
    if (_name.text.trim().isEmpty) {
      setState(() => _tried = true);
      return;
    }
    setState(() {
      _tried = false;
      _step = _Step.people;
    });
  }

  Future<void> _finish() async {
    final named = [
      for (final p in _people)
        if (p.name.text.trim().isNotEmpty) p,
    ];
    final badUpi = named.any((p) => p.upi.text.trim().isNotEmpty && !isUpiId(p.upi.text));
    if (_people.first.name.text.trim().isEmpty || badUpi) {
      setState(() => _tried = true);
      return;
    }
    setState(() => _busy = true);
    final mates = [
      for (final (i, p) in named.indexed)
        Flatmate(id: newId(), name: p.name.text.trim(), tint: i, upi: p.upi.text.trim()),
    ];
    try {
      await widget.store.createFlat(
        name: _name.text.trim(),
        enamel: _enamel.name,
        currency: _currency,
        mates: mates,
        me: mates.first.id,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        say(context, 'The fridge could not be saved. Check the connection and try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: sizTheme(_enamel),
    child: Scaffold(
      backgroundColor: _enamel.page,
      body: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 820;
          final door = _SetupDoor(
            name: _step == _Step.hello ? 'SIZ' : _name.text.trim(),
            enamel: _enamel,
            cat: _step == _Step.hello,
          );
          final form = AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
            child: KeyedSubtree(key: ValueKey(_step), child: _form()),
          );
          if (wide) {
            return CustomPaint(
              painter: TilePainter(_enamel, light: true),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: Row(
                    children: [
                      const SizedBox(width: 32),
                      Expanded(
                        flex: 5,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 430, maxHeight: 860),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 34),
                              child: door,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 48),
                      Expanded(
                        flex: 5,
                        child: Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 14),
                            child: DecoratedBox(
                              decoration: const WallPaper(),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(32, 40, 32, 34),
                                child: form,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 18),
                    ],
                  ),
                ),
              ),
            );
          }
          // With the keyboard up there is little room left; the form wins.
          final low = box.maxHeight < 600;
          final share = switch (_step) {
            _Step.hello => low ? .4 : .59,
            _Step.door => low ? .26 : .5,
            _Step.people => low ? .14 : .22,
          };
          return Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: TilePainter(_enamel))),
              Column(
                children: [
                  AnimatedContainer(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 380),
                    curve: Curves.easeOutCubic,
                    height: box.maxHeight * share,
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        minHeight: 560,
                        maxHeight: 560,
                        child: SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(6, 12, 6, 0),
                            child: door,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                      ),
                      child: SafeArea(
                        top: false,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                          child: form,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _form() => switch (_step) {
    _Step.hello => _hello(),
    _Step.door => _doorForm(),
    _Step.people => _peopleForm(),
  };

  Widget _hello() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: Text('The fridge door your flat shares', style: Type.title),
      ),
      const SizedBox(height: 8),
      const Text(
        'Bills, chores and the shopping list in one place. Math is overrated. Trust the app.',
        style: Type.body,
      ),
      const SizedBox(height: 18),
      PressButton(
        label: 'Set up our fridge',
        wide: true,
        onTap: () => setState(() => _step = _Step.door),
      ),
      const SizedBox(height: 10),
      PressButton(label: 'Look round a sample flat', quiet: true, wide: true, onTap: _sample),
      Center(
        child: LinkButton(
          label: 'Join with a code',
          onTap: () => openPage<void>(context, (_) => JoinPage(store: widget.store)),
        ),
      ),
    ],
  );

  Widget _back(_Step to, String title) => Row(
    children: [
      IconPress(glyph: Glyph.back, label: 'Back', onTap: () => setState(() => _step = to)),
      const SizedBox(width: 2),
      Expanded(
        child: Semantics(header: true, child: Text(title, style: Type.heading)),
      ),
    ],
  );

  Widget _doorForm() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _back(_Step.hello, 'Dress the door'),
      const SizedBox(height: 10),
      Field(
        controller: _name,
        label: 'What do you call the flat?',
        hint: 'Shanti, 4B, Monkey House',
        max: 14,
        capital: TextCapitalization.words,
        onChanged: (_) => setState(() {}),
        onSubmit: (_) => _next(),
        error: _tried && _name.text.trim().isEmpty ? 'Spell something out in magnets.' : null,
      ),
      const SizedBox(height: 16),
      EnamelPicker(value: _enamel, onChanged: (e) => setState(() => _enamel = e)),
      const SizedBox(height: 18),
      PressButton(label: 'Next, the people', wide: true, onTap: _next),
    ],
  );

  Widget _peopleForm() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _back(_Step.door, 'Who lives there?'),
      const SizedBox(height: 4),
      const Text(
        'UPI IDs are optional. They let people pay you back in two taps.',
        style: Type.small,
      ),
      const SizedBox(height: 12),
      for (final (i, p) in _people.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: ValueListenableBuilder(
                  valueListenable: p.name,
                  builder: (context, v, _) =>
                      MateMagnet(Flatmate(id: '', name: v.text, tint: i), size: 34),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Field(
                  controller: p.name,
                  semantic: i == 0 ? 'Your name' : 'Flatmate ${i + 1}',
                  hint: i == 0 ? 'Your name' : 'Flatmate',
                  max: 24,
                  capital: TextCapitalization.words,
                  error: i == 0 && _tried && p.name.text.trim().isEmpty
                      ? 'Put yourself first.'
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Field(
                  controller: p.upi,
                  semantic: 'UPI ID',
                  hint: 'name@bank',
                  max: 80,
                  capital: TextCapitalization.none,
                  keyboard: TextInputType.emailAddress,
                  error: _tried && p.upi.text.trim().isNotEmpty && !isUpiId(p.upi.text)
                      ? 'It looks like name@bank.'
                      : null,
                ),
              ),
            ],
          ),
        ),
      Row(
        children: [
          if (_people.length < maxFlatmates)
            LinkButton(
              glyph: Glyph.plus,
              label: 'Another flatmate',
              onTap: () => setState(() => _people.add(_Person())),
            ),
          const Spacer(),
          Press(
            onTap: () => setState(
              () => _currency = Currency.values[(_currency.index + 1) % Currency.values.length],
            ),
            label: 'Currency, ${_currency.label}. Change',
            radius: 10,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 46),
              child: Center(
                child: Text(
                  'Bills in ${_currency.code}',
                  style: Type.strong.copyWith(
                    fontSize: 15,
                    color: biro,
                    decoration: TextDecoration.underline,
                    decorationColor: biro.withValues(alpha: .45),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      PressButton(label: 'Plug it in', wide: true, busy: _busy, onTap: _finish),
    ],
  );
}

/// A live door with only the name on it. Letters land as they are typed, and
/// can already be dragged about.
class _SetupDoor extends StatefulWidget {
  const _SetupDoor({required this.name, required this.enamel, required this.cat});
  final String name;
  final Enamel enamel;
  final bool cat;

  @override
  State<_SetupDoor> createState() => _SetupDoorState();
}

class _SetupDoorState extends State<_SetupDoor> with SingleTickerProviderStateMixin {
  late final DoorWorld _world = DoorWorld(onClack: () => Haptics.light())
    ..lettersOnly = true
    ..dropNew = true;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  final Map<int, (DoorItem, Offset)> _hands = {};

  void _tick(Duration now) {
    final dt = _last == Duration.zero ? 1 / 60 : (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (!_world.step(dt) && _hands.isEmpty) _ticker.stop();
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    unawaited(_ticker.start());
  }

  void _sync() {
    _world.sync(
      FlatData(
        flat: Flat(
          id: 'draft',
          name: widget.name,
          enamel: widget.enamel.name,
          currency: Currency.inr,
          everyone: const [],
        ),
      ),
      me: '',
      now: DateTime.now(),
    );
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _world.still = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(_SetupDoor old) {
    super.didUpdateWidget(old);
    if (old.name != widget.name || old.enamel != widget.enamel) {
      _sync();
      _wake();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _world.dispose();
    super.dispose();
  }

  void _up(PointerEvent e) {
    final hand = _hands.remove(e.pointer);
    if (hand == null) return;
    _world.drop(hand.$1, Offset.zero);
    _wake();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      if (_world.resize(size, MediaQuery.devicePixelRatioOf(context), 1)) {
        _sync();
        _wake();
      }
      return Semantics(
        label: widget.name.isEmpty
            ? 'An empty ${widget.enamel.label.toLowerCase()} fridge door'
            : 'A ${widget.enamel.label.toLowerCase()} fridge door with ${widget.name} in letter magnets',
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            final hit = _world.hit(e.localPosition);
            if (hit == null) return;
            _world.grab(hit);
            _hands[e.pointer] = (hit, hit.body.target - e.localPosition);
            _wake();
          },
          onPointerMove: (e) {
            final hand = _hands[e.pointer];
            if (hand == null) return;
            _world.dragTo(hand.$1, e.localPosition + hand.$2);
            _wake();
          },
          onPointerUp: _up,
          onPointerCancel: _up,
          child: Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(child: CustomPaint(painter: DoorPainter(widget.enamel))),
              ),
              if (widget.cat)
                Positioned(
                  left: size.width * .5 - 100,
                  top: 128,
                  child: const IgnorePointer(child: BigCatMagnet(size: 200)),
                ),
              Positioned.fill(child: CustomPaint(painter: DoorItemsPainter(_world))),
            ],
          ),
        ),
      );
    },
  );
}
