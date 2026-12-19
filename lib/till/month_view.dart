import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../engine/month.dart';
import '../fridge/art/glyphs.dart';
import '../platform/haptics.dart';
import '../platform/share.dart';
import '../platform/sounds.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../theme/words.dart';
import '../widgets/controls.dart';
import 'month_sheet.dart';
import 'till_paint.dart';

/// Prints a month and leaves it up to be read and sent.
Future<void> showMonth(
  BuildContext context,
  FlatStore store,
  DateTime month, {
  required VoidCallback onSettle,
}) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    opaque: false,
    barrierDismissible: true,
    barrierLabel: 'Put the receipt away',
    barrierColor: const Color(0xB31F2766),
    transitionDuration: const Duration(milliseconds: 240),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (context, a, b) => Scaffold(
      backgroundColor: Colors.transparent,
      body: MonthView(store: store, month: month, onSettle: onSettle),
    ),
    transitionsBuilder: (context, a, b, child) => FadeTransition(opacity: a, child: child),
  ),
);

class MonthView extends StatefulWidget {
  const MonthView({
    super.key,
    required this.store,
    required this.month,
    required this.onSettle,
  });
  final FlatStore store;
  final DateTime month;
  final VoidCallback onSettle;

  @override
  State<MonthView> createState() => _MonthViewState();
}

class _MonthViewState extends State<MonthView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  late DateTime _month = widget.month;
  late MonthSheet _sheet = _make();
  double _fed = 0;

  /// 0 while it prints. Then the cutter, and the printer leaves: 1 is done.
  double _done = 0;
  double _clock = 0;
  double _stamped = 0;
  bool _busy = false;

  FlatStore get _store => widget.store;

  MonthSheet _make() => MonthSheet(
    _store.monthReport(_month),
    _store.data,
    me: _store.me,
    now: _store.now,
  );

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    unawaited(_ticker.start());
    WidgetsBinding.instance.addPostFrameCallback((_) => _store.sawMonth(_month));
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  bool get _still => MediaQuery.disableAnimationsOf(context);

  void _tick(Duration now) {
    final dt = _last == Duration.zero
        ? 1 / 60
        : ((now - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = now;
    setState(() {
      if (_still) {
        _fed = _sheet.height;
        _done = _stamped = 1;
      } else if (_fed < _sheet.height) {
        // It starts slowly enough to read, then gets on with it.
        _fed = math.min(_sheet.height, _fed + dt * (300 + _fed * .9));
        _clock += dt;
        if (_clock > .062) {
          _clock = 0;
          Sounds.play(Sound.line, level: .8);
          Haptics.tick();
        }
        if (_fed >= _sheet.height) {
          Sounds.play(Sound.cut);
          Haptics.medium();
        }
      } else if (_done < 1) {
        _done = math.min(1, _done + dt / .5);
      } else if (_stamped < 1) {
        final before = _stamped;
        _stamped = math.min(1, _stamped + dt / .2);
        if (before < .7 && _stamped >= .7) {
          Sounds.play(Sound.stamp);
          Haptics.medium();
        }
      }
    });
    if (_done >= 1 && _stamped >= 1) _ticker.stop();
  }

  void _skip() {
    if (_done >= 1) return;
    setState(() {
      _fed = _sheet.height;
      _done = 1;
    });
  }

  void _turnTo(DateTime month) => setState(() {
    _month = month;
    _sheet = _make();
    _fed = _sheet.height;
    _done = _stamped = 1;
    _store.sawMonth(month);
  });

  Future<void> _share() async {
    setState(() => _busy = true);
    final box = context.findRenderObject() as RenderBox?;
    final from = box == null ? null : box.localToGlobal(Offset.zero) & const Size(40, 40);
    Shared result;
    try {
      result = await sharePicture(
        await _sheet.toPng(),
        name: '${_store.flat.name.toLowerCase().replaceAll(' ', '-')}-${monthKey(_month)}',
        text: '${_store.flat.name}, ${monthTitle(_month, _store.now)}',
        from: from,
      );
    } catch (_) {
      result = Shared.failed;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case Shared.saved:
        say(context, 'Saved with your downloads.');
      case Shared.failed:
        say(context, 'The picture could not be made. Try once more.');
      case Shared.sent:
      case Shared.dropped:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final scale = math.min(1.18, (size.width - 34) / _sheet.width);
    final wide = _sheet.width * scale;
    final enamel = Enamel.of(_store.flat.enamel);
    final printing = _done < 1;
    const till = 96.0;
    final slideOff = Curves.easeIn.transform(_done);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: printing ? _skip : () => Navigator.pop(context),
      child: Stack(
        children: [
          if (printing)
            // Coming out of the printer, top first.
            Positioned.fill(
              child: CustomPaint(
                painter: FeedPainter(
                  sheet: Size(_sheet.width, _sheet.height),
                  fed: _fed,
                  slot: size.height - till + tillSlot,
                  scale: scale,
                  draw: (c) => _sheet.paint(c, stickers: 0),
                ),
              ),
            )
          else
            Positioned.fill(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(top: pad.top + 84, bottom: pad.bottom + 116),
                child: Center(
                  child: GestureDetector(
                    onTap: () {},
                    child: Semantics(
                      label: _sheet.readOut(),
                      child: CustomPaint(
                        size: Size(wide, _sheet.height * scale),
                        painter: _SheetPainter(_sheet, scale, _stamped),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (printing)
            Positioned(
              left: 0,
              right: 0,
              bottom: -slideOff * (till + 20),
              height: till,
              child: Center(
                child: SizedBox(
                  width: math.min(size.width, wide + 70),
                  height: till,
                  child: CustomPaint(
                    painter: TillPainter(enamel, foot: 30),
                    foregroundPainter: CutterPainter(enamel),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 26),
                        child: Text(
                          'Tap to skip to the end',
                          style: Type.small.copyWith(color: ink),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
          else ...[
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ColoredBox(
                color: ink,
                child: SafeArea(bottom: false, child: _months()),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ColoredBox(
                color: ink,
                child: SafeArea(top: false, child: _buttons()),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _months() {
    final all = MonthReport.months(_store.data);
    final i = all.indexOf(DateTime(_month.year, _month.month));
    final older = i >= 0 && i + 1 < all.length ? all[i + 1] : null;
    final newer = i > 0 ? all[i - 1] : null;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Row(
            children: [
              _Step(
                glyph: Glyph.back,
                label: older == null ? 'No older month' : monthTitle(older, _store.now),
                onTap: older == null ? null : () => _turnTo(older),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    monthTitle(_month, _store.now),
                    style: Type.heading.copyWith(color: Colors.white),
                  ),
                ),
              ),
              _Step(
                glyph: Glyph.next,
                label: newer == null ? 'No newer month' : monthTitle(newer, _store.now),
                onTap: newer == null ? null : () => _turnTo(newer),
              ),
              const SizedBox(width: 6),
              _Step(
                glyph: Glyph.close,
                label: 'Put the receipt away',
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buttons() {
    final open = _store.data.plan.isNotEmpty;
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Row(
            children: [
              Expanded(
                child: PressButton(
                  label: savesPictures ? 'Save it' : 'Send it',
                  glyph: Glyph.share,
                  wide: true,
                  busy: _busy,
                  quiet: open,
                  onTap: _share,
                ),
              ),
              if (open) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: PressButton(
                    label: 'Settle up',
                    bright: true,
                    wide: true,
                    onTap: () {
                      Navigator.pop(context);
                      widget.onSettle();
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.glyph, required this.label, required this.onTap});
  final Glyph glyph;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    excludeFromSemantics: true,
    child: Press(
      onTap: onTap,
      label: label,
      radius: 23,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: onTap == null ? const Color(0xFF3A437F) : Colors.white,
          shape: BoxShape.circle,
        ),
        child: Center(
          child: GlyphIcon(glyph, size: 22, color: onTap == null ? const Color(0xFF8C93C4) : ink),
        ),
      ),
    ),
  );
}

class _SheetPainter extends CustomPainter {
  const _SheetPainter(this.sheet, this.scale, this.stamped);
  final MonthSheet sheet;
  final double scale;
  final double stamped;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(scale);
    final r = Rect.fromLTWH(0, 0, sheet.width, sheet.height);
    for (final (d, blur, a) in const [(3.0, 2.0, .24), (14.0, 14.0, .24)]) {
      canvas.drawRect(
        r.translate(d * .4, d),
        Paint()
          ..color = Color.fromRGBO(12, 16, 50, a)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );
    }
    sheet.paint(canvas, stickers: stamped);
  }

  @override
  bool shouldRepaint(_SheetPainter old) =>
      old.sheet != sheet || old.stamped != stamped || old.scale != scale;
}
