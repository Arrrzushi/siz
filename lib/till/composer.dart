import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../engine/money.dart';
import '../engine/quick_add.dart';
import '../engine/split.dart';
import '../fridge/art/glyphs.dart';
import '../fridge/receipt.dart';
import '../models/models.dart';
import '../platform/haptics.dart';
import '../platform/photos.dart';
import '../platform/sounds.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../widgets/controls.dart';
import 'idle_sheet.dart';
import 'till_paint.dart';

/// What the printer already knows when it is brought out.
class TillStart {
  const TillStart({this.line = '', this.bought = const [], this.repeat});
  final String line;

  /// Shopping this bill is for.
  final List<ShoppingItem> bought;

  /// A bill that has come round and is waiting for its amount.
  final Repeat? repeat;
}

/// What has been typed so far, for the full form to carry on from.
class TillDraft {
  const TillDraft({
    required this.title,
    required this.amount,
    required this.payer,
    required this.people,
    required this.on,
    required this.note,
    required this.every,
    required this.bought,
    this.mode = SplitMode.equal,
    this.values = const {},
    this.photo,
  });
  final String title;
  final int? amount;
  final String payer;
  final List<String> people;
  final DateTime on;
  final String note;
  final Every? every;
  final List<ShoppingItem> bought;
  final SplitMode mode;
  final Map<String, int> values;

  /// The photo clipped to it.
  final PickedPhoto? photo;
}

/// The receipt printer. Say a bill in one line and watch it print.
class Till extends StatefulWidget {
  const Till({
    super.key,
    required this.store,
    required this.onPrinted,
    required this.onDetails,
    this.start = const TillStart(),
    this.autofocus = false,
    this.foot = 0,
    this.onSkip,
    this.onMonth,
  });
  final FlatStore store;
  final void Function(Bill bill, Undo undo) onPrinted;
  final void Function(TillDraft draft) onDetails;
  final TillStart start;
  final bool autofocus;

  /// How far the body runs on below, under a phone's home bar.
  final double foot;

  /// Set where the till is always out: between bills it shows the month so far.
  final void Function(DateTime)? onMonth;

  /// Offered when the bill came round by itself.
  final VoidCallback? onSkip;

  @override
  State<Till> createState() => _TillState();
}

class _TillState extends State<Till> with SingleTickerProviderStateMixin {
  final _line = _LineController();
  final _focus = FocusNode(debugLabel: 'till line');
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  String _id = newId();
  Bill? _like;
  PickedPhoto? _photo;
  late List<ShoppingItem> _bought = widget.start.bought;
  late Repeat? _repeat = widget.start.repeat;
  String? _nag;
  double _shake = 0;

  ReceiptSheet? _sheet;
  String _sheetKey = '';
  double _fed = 0;

  /// 0 while typing; then the last feed, the cut, and the paper taken away.
  double _printing = 0;
  double _lineClock = 0;
  bool _cut = false;
  double _wide = 300;
  double _room = 300;

  FlatStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _line.addListener(_typed);
    _begin();
  }

  @override
  void didUpdateWidget(Till old) {
    super.didUpdateWidget(old);
    if (old.start != widget.start) {
      _bought = widget.start.bought;
      _repeat = widget.start.repeat;
      _begin();
    }
  }

  void _begin() {
    final r = _repeat;
    if (r != null) {
      _like = _store.billLike(r);
      _fill(r.title, r.amount, r.paidBy);
    } else if (widget.start.line.isNotEmpty) {
      _line.value = TextEditingValue(
        text: widget.start.line,
        selection: TextSelection.collapsed(offset: widget.start.line.length),
      );
    }
  }

  @override
  void dispose() {
    // Put away while the paper was still coming out. It was asked for, so it
    // goes up all the same.
    if (_going case final q?) _putUp(q);
    _ticker.dispose();
    _line.dispose();
    _focus.dispose();
    super.dispose();
  }

  QuickBill _read() => _store.readLine(_line.text);

  void _typed() {
    _line.marks = _read().marks;
    if (_nag != null) _nag = null;
    setState(() {});
    _wake();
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
        : ((now - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = now;
    final still = MediaQuery.disableAnimationsOf(context);
    final want = _line.text.trim().isEmpty && _printing == 0
        ? _idleFeed
        : (_sheet?.height ?? 0) + (_printing > 0 ? 26 : 0);
    var moving = false;
    if ((_fed - want).abs() > .5) {
      moving = true;
      final step = dt * (_fed < want ? 900 : 1500);
      _fed = still || (want - _fed).abs() <= step ? want : _fed + step * (want - _fed).sign;
    }
    if (_printing > 0) {
      moving = true;
      if (_printing < 1) {
        // The printer chatters while the last of the paper comes out.
        _lineClock += dt;
        if (_lineClock > .055) {
          _lineClock = 0;
          Sounds.play(Sound.line);
          Haptics.tick();
        }
        _printing = still ? 1 : math.min(1, _printing + dt / .34);
      } else {
        if (!_cut) {
          _cut = true;
          Sounds.play(Sound.cut);
          Haptics.medium();
        }
        _printing = still ? 2 : math.min(2, _printing + dt / .3);
        if (_printing >= 2) {
          _finish();
          moving = false;
        }
      }
    }
    if (_shake > 0) {
      moving = true;
      _shake = math.max(0, _shake - dt * 2.6);
    }
    setState(() {});
    if (!moving) _ticker.stop();
  }

  double get _idleFeed => _room < 190 ? 0 : _idle?.height ?? 16;

  IdleSheet? _idle;

  IdleSheet _idleSheet(double width) {
    final now = _store.now;
    final report = widget.onMonth == null ? null : _store.monthReport(now);
    return _idle = report == null || report.bills.isEmpty
        ? IdleSheet.tips(width, other: _other(), currency: _store.currency.code)
        : IdleSheet.month(width, report, _store.data);
  }

  // Printing -----------------------------------------------------------------

  QuickBill? _going;

  void _print() {
    if (_printing > 0) return;
    final q = _read();
    if (!q.ready) {
      setState(() {
        _nag = _line.text.trim().isEmpty
            ? 'Say what it was and how much.'
            : q.problem ?? (q.amount == null ? 'How much was it?' : 'What was it for?');
        if (!MediaQuery.disableAnimationsOf(context)) _shake = 1;
      });
      Haptics.light();
      _focus.requestFocus();
      _wake();
      return;
    }
    _going = q;
    _cut = false;
    _printing = .01;
    _wake();
  }

  void _finish() {
    _putUp(_going!);
    _going = null;
    _id = newId();
    _like = null;
    _photo = null;
    _bought = const [];
    _repeat = null;
    _printing = 0;
    _cut = false;
    _fed = 0;
    _line.clear();
  }

  /// Does not wait for this screen to still be there.
  void _putUp(QuickBill q) {
    final id = _id, like = _like, photo = _photo, bought = _bought, repeat = _repeat;
    final store = _store;
    final tell = widget.onPrinted;
    unawaited(() async {
      if (photo != null) await store.clipPhoto(id, photo);
      final (bill, undo) = await store.putUp(
        q,
        id: id,
        like: like,
        bought: bought,
        from: repeat,
      );
      tell(bill, undo);
    }());
  }

  // Keys ---------------------------------------------------------------------

  /// Writes a bill into the line with its amount picked out, so the next
  /// thing typed replaces it.
  void _fill(String title, int amount, String payer) {
    final text = _store.lineFor(title, amount, payer);
    final number = formatMoney(amount, _store.currency, symbol: false).replaceAll(',', '');
    final at = title.length + 1;
    _line.value = TextEditingValue(
      text: text,
      selection: TextSelection(baseOffset: at, extentOffset: at + number.length),
    );
  }

  void _useUsual(Bill b) {
    _like = b;
    _fill(b.title, b.amount, b.paidBy);
    _focus.requestFocus();
  }

  /// Keys type into the line, so they teach it as they go.
  void _say(MarkKind kind, String words) {
    final q = _read();
    final old = q.marks.where((m) => m.kind == kind).firstOrNull;
    final text = _line.text;
    final String next;
    if (old != null) {
      next = text.replaceRange(old.start, old.end, words);
    } else {
      final t = text.trimRight();
      next = '$t${t.isEmpty || t.endsWith(',') ? ' ' : ', '}$words';
    }
    final tidy = next.replaceAll(RegExp(r'\s*,\s*$'), '').replaceAll(RegExp(r'\s+,'), ',');
    _line.value = TextEditingValue(
      text: tidy,
      selection: TextSelection.collapsed(offset: tidy.length),
    );
  }

  Future<void> _attach() async {
    if (_photo != null) {
      setState(() => _photo = null);
      return;
    }
    try {
      final p = await pickPhoto(camera: hasCamera);
      if (mounted && p != null) setState(() => _photo = p);
    } on PhotoProblem catch (e) {
      if (mounted) setState(() => _nag = e.message);
    }
  }

  void _details() {
    final q = _read();
    final bill = _store.draft(q, id: _id, like: _like, bought: _bought);
    widget.onDetails(
      TillDraft(
        title: q.title,
        amount: q.amount,
        payer: q.payer,
        people: bill?.shares.keys.toList() ?? q.people,
        on: q.on,
        note: q.note,
        every: q.every,
        bought: _bought,
        mode: bill?.mode ?? SplitMode.equal,
        values: bill?.values ?? const {},
        photo: _photo,
      ),
    );
  }

  // Building -----------------------------------------------------------------

  String _status(QuickBill q, Bill? bill) {
    if (_nag != null) return _nag!;
    if (_line.text.trim().isEmpty) return 'What it was, how much, who paid.';
    if (q.problem != null) return q.problem!;
    if (q.amount == null) return 'How much was it?';
    if (q.title.isEmpty) return 'What was it for?';
    if (bill == null) return 'Who is in on it?';
    String money(int v) => formatMoney(v, _store.currency, receipt: true);
    final mine = bill.shares[_store.me] ?? 0;
    final again = switch (q.every) {
      Every.month => ' Again every month.',
      Every.week => ' Again every week.',
      null => '',
    };
    if (bill.paidBy == _store.me) {
      final back = bill.amount - mine;
      return back == 0 ? 'All yours.$again' : 'You get back ${money(back)}.$again';
    }
    final payer = _store.flat.mate(bill.paidBy).name;
    return mine == 0
        ? 'You are not in this one.$again'
        : 'You owe $payer ${money(mine)}.$again';
  }

  @override
  Widget build(BuildContext context) {
    final q = _going ?? _read();
    final bill = _store.draft(q, id: _id, like: _like, bought: _bought);
    final enamel = Enamel.of(_store.flat.enamel);
    final wrong = _nag != null || q.problem != null;
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              _wide = box.maxWidth;
              _room = box.maxHeight;
              return _paper(q, bill, enamel);
            },
          ),
        ),
        Transform.translate(
          offset: Offset(math.sin(_shake * 26) * 5 * _shake, 0),
          child: CustomPaint(
            painter: TillPainter(enamel, foot: widget.foot),
            foregroundPainter: CutterPainter(enamel),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, tillLid + 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _display(_status(q, bill), wrong),
                  const SizedBox(height: 10),
                  SizedBox(height: 52, child: _quickKeys(q)),
                  const SizedBox(height: 10),
                  _mainKeys(),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _paper(QuickBill q, Bill? bill, Enamel enamel) {
    final width = math.min(_wide - 64, 290.0);
    final every = _room > 380;
    final text = ReceiptText.draft(
      id: _id,
      title: q.title,
      on: q.on,
      payer: q.payer,
      flat: _store.flat,
      me: _store.me,
      bill: bill,
      note: q.note,
      items: [for (final i in _bought) i.name],
      everyLine: every,
    );
    final key = '$width${text.key}';
    if (key != _sheetKey && _going == null || _sheet == null) {
      _sheetKey = key;
      _sheet = ReceiptSheet(text, width: width, large: true, zoom: .86, top: 18);
      WidgetsBinding.instance.addPostFrameCallback((_) => _wake());
    }
    final sheet = _sheet!;
    final live = _line.text.trim().isNotEmpty || _going != null;
    final idle = live ? null : _idleSheet(width);
    if (idle != null && _fed != _idleFeed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _wake());
    }
    final tall = idle?.height ?? sheet.height + 26;
    final scale = math.min(1.0, (_room - 10) / tall);
    final month = widget.onMonth;
    return Semantics(
      label: live ? _readOut(text) : null,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: FeedPainter(
                sheet: Size(sheet.width, sheet.height),
                fed: _fed,
                slot: _room + tillSlot,
                scale: scale,
                away: _printing <= 1 ? 0 : _printing - 1,
                draw: (c) {
                  if (idle != null) return idle.paint(c);
                  sheet.paintBody(c, torn: false);
                  // The blank tail that feeds out before the cut.
                  c.drawRect(
                    Rect.fromLTWH(0, sheet.height - 1, sheet.width, 40),
                    Paint()..color = paper,
                  );
                },
              ),
            ),
          ),
          if (idle != null && month != null && idle.label.contains('so far'))
            Positioned(
              bottom: 0,
              left: (_wide - width * scale) / 2,
              width: width * scale,
              height: math.max(44, _fed * scale),
              child: Press(
                onTap: () => month(_store.now),
                label: idle.label,
                radius: 4,
                child: const SizedBox.expand(),
              ),
            ),
          if (_photo != null && _printing <= 1)
            Positioned(
              right: math.max(8, (_wide - width * scale) / 2 - 30),
              bottom: math.max(8, _fed * scale - 96),
              child: _Clipped(photo: _photo!),
            ),
        ],
      ),
    );
  }

  String _readOut(ReceiptText t) =>
      'The receipt so far. ${t.title}, ${t.payer}, total ${t.total}';

  Widget _display(String status, bool wrong) => LcdGlass(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(15, 11, 13, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: 'Add a bill in one line',
            textField: true,
            child: TextField(
              controller: _line,
              focusNode: _focus,
              autofocus: widget.autofocus,
              enabled: _printing == 0,
              minLines: 1,
              maxLines: 2,
              keyboardType: TextInputType.text,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              // On the web an autofill form is focused again after this field has
              // gone, which throws. A bill has nothing to fill in anyway.
              autofillHints: null,
              autocorrect: false,
              enableSuggestions: false,
              inputFormatters: [
                LengthLimitingTextInputFormatter(140),
                FilteringTextInputFormatter.deny(RegExp('\n')),
              ],
              onSubmitted: (_) => _print(),
              onEditingComplete: () {},
              cursorWidth: 10,
              cursorRadius: Radius.zero,
              cursorColor: lcdInk.withValues(alpha: .7),
              style: _lcd.copyWith(fontSize: 23),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 5),
                hintText: 'Blinkit 1246, ${_other()} paid',
                hintMaxLines: 1,
                hintStyle: _lcd.copyWith(
                  fontSize: 23,
                  color: lcdInk.withValues(alpha: .62),
                ),
              ),
            ),
          ),
          const SizedBox(height: 3),
          Semantics(
            liveRegion: wrong,
            child: Row(
              children: [
                if (wrong) ...[
                  const GlyphIcon(Glyph.alert, size: 16, color: lcdInk),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    status,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _lcd.copyWith(fontSize: 17),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  static final TextStyle _lcd = Type.till.copyWith(color: lcdInk, height: 1.05);

  /// With nothing typed, a key for each thing this flat keeps buying. After
  /// that, the words people add to a bill.
  Widget _quickKeys(QuickBill q) {
    final Widget row;
    final empty = _line.text.trim().isEmpty;
    if (empty) {
      final usuals = _store.usuals();
      if (usuals.isEmpty) {
        return Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Try "momos 600 with ${_other()}" or "rent 48000 every month".',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Type.small.copyWith(color: ink),
          ),
        );
      }
      row = Row(
        children: [
          for (final b in usuals)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: KeyCap(
                label: '${b.title} again, ${formatMoney(b.amount, _store.currency)} last time',
                onTap: () => _useUsual(b),
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 130),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        b.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: _capped(context),
                        style: Type.strong.copyWith(fontSize: 14.5, height: 1.15),
                      ),
                      Text(
                        formatMoney(b.amount, _store.currency),
                        textScaler: _capped(context),
                        style: Type.small.copyWith(fontSize: 12.5, height: 1.15),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    } else {
      final usesMonth = q.every == Every.month;
      row = Row(
        children: [
          for (final m in _store.flat.mates)
            Padding(
              padding: const EdgeInsets.only(right: 7),
              child: KeyCap(
                label: m.id == _store.me ? 'I paid' : '${m.name} paid',
                selected: q.payer == m.id,
                padding: const EdgeInsets.fromLTRB(7, 4, 10, 4),
                face: q.payer == m.id ? const Color(0xFFDDE4FF) : Colors.white,
                side: q.payer == m.id ? ink : const Color(0xFFA7B0BF),
                onTap: () => _say(
                  MarkKind.payer,
                  m.id == _store.me ? 'I paid' : '${m.name} paid',
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MateMagnet(m, size: 25),
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 96),
                      child: Text(
                        m.id == _store.me ? 'I paid' : '${m.name} paid',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: _capped(context),
                        style: Type.strong.copyWith(fontSize: 14, height: 1.1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_repeat == null)
            KeyCap(
              label: 'Every month',
              selected: usesMonth,
              face: usesMonth ? const Color(0xFFDDE4FF) : Colors.white,
              side: usesMonth ? ink : const Color(0xFFA7B0BF),
              onTap: () => usesMonth ? _unsay(MarkKind.every) : _say(MarkKind.every, 'every month'),
              child: Text(
                'Every month',
                textScaler: _capped(context),
                style: Type.strong.copyWith(fontSize: 14, height: 1.1),
              ),
            ),
        ],
      );
    }
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => const LinearGradient(
        colors: [Colors.white, Colors.white, Color(0x00FFFFFF)],
        stops: [0, .93, 1],
      ).createShader(r),
      child: SingleChildScrollView(
        key: ValueKey(empty),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(right: 22, top: 1),
        child: row,
      ),
    );
  }

  static TextScaler _capped(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);

  String _other() =>
      _store.flat.mates.where((m) => m.id != _store.me).firstOrNull?.name ?? 'Kabir';

  void _unsay(MarkKind kind) {
    final m = _read().marks.where((m) => m.kind == kind).firstOrNull;
    if (m == null) return;
    _say(kind, '');
  }

  Widget _mainKeys() {
    final scaler = _capped(context);
    return Row(
      children: [
        Expanded(
          flex: 10,
          child: widget.onSkip != null && _repeat != null
              ? KeyCap(
                  label: 'Skip it this time',
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  onTap: widget.onSkip,
                  child: _keyText('Skip it', scaler),
                )
              : KeyCap(
                  label: 'Open the full form',
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  onTap: _details,
                  child: _keyText('Details', scaler),
                ),
        ),
        const SizedBox(width: 8),
        KeyCap(
          label: _photo == null ? 'Add a photo of the receipt' : 'Take the photo off',
          selected: _photo != null,
          height: 48,
          face: _photo == null ? Colors.white : const Color(0xFFDDE4FF),
          side: _photo == null ? const Color(0xFFA7B0BF) : ink,
          onTap: () => unawaited(_attach()),
          child: const GlyphIcon(Glyph.camera, size: 22),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 13,
          child: KeyCap(
            label: 'Print it and put it on the fridge',
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            face: plastics[0].face,
            side: plastics[0].side,
            onTap: _print,
            child: _keyText('Print it', scaler, color: Colors.white, size: 17),
          ),
        ),
      ],
    );
  }

  Widget _keyText(String s, TextScaler scaler, {Color color = ink, double size = 15.5}) =>
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          s,
          textScaler: scaler,
          style: Type.strong.copyWith(fontSize: size, height: 1.1, color: color),
        ),
      );
}

/// The photo, held to the paper with a paper clip until it is printed.
class _Clipped extends StatelessWidget {
  const _Clipped({required this.photo});
  final PickedPhoto photo;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: .07,
    child: Container(
      width: 64,
      height: 80,
      padding: const EdgeInsets.all(4),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Color(0x4D161A3C), blurRadius: 7, offset: Offset(2, 4))],
      ),
      child: Image.memory(
        photo.bytes,
        fit: BoxFit.cover,
        cacheWidth: 180,
        semanticLabel: 'Photo of the receipt',
      ),
    ),
  );
}

/// Shows what has been understood the way an LCD can: dark blocks with the
/// letters left clear.
class _LineController extends TextEditingController {
  List<Mark> marks = const [];

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final t = text;
    if (marks.isEmpty || t.isEmpty) return TextSpan(style: style, text: t);
    final on = [...marks]..sort((a, b) => a.start.compareTo(b.start));
    final spans = <TextSpan>[];
    var at = 0;
    for (final m in on) {
      if (m.start < at || m.end > t.length) continue;
      if (m.start > at) spans.add(TextSpan(text: t.substring(at, m.start)));
      spans.add(
        TextSpan(
          text: t.substring(m.start, m.end),
          style: m.kind == MarkKind.amount
              ? TextStyle(backgroundColor: lcdInk, color: lcdGlass)
              : TextStyle(
                  decoration: TextDecoration.underline,
                  decorationColor: lcdInk.withValues(alpha: .8),
                  decorationThickness: 2,
                ),
        ),
      );
      at = m.end;
    }
    if (at < t.length) spans.add(TextSpan(text: t.substring(at)));
    return TextSpan(style: style, children: spans);
  }
}

/// The other things that can go up.
enum TillOther { chore, shopping, note, dress }

/// The till on a phone: up from the bottom of the screen, over the fridge.
class TillRoute extends PageRoute<void> {
  TillRoute({
    required this.store,
    required this.start,
    required this.onPrinted,
    required this.onDetails,
    required this.onOther,
    this.onSkip,
  });
  final FlatStore store;
  final TillStart start;
  final void Function(Bill, Undo) onPrinted;
  final void Function(TillDraft) onDetails;
  final void Function(TillOther) onOther;
  final VoidCallback? onSkip;

  @override
  bool get opaque => false;
  @override
  bool get barrierDismissible => true;
  @override
  String get barrierLabel => 'Put the till away';
  @override
  Color get barrierColor => const Color(0xB31F2766);
  @override
  bool get maintainState => true;
  @override
  Duration get transitionDuration => const Duration(milliseconds: 300);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 200);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    void leave(VoidCallback then) {
      Navigator.of(context).pop();
      then();
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).pop(),
        child: Column(
          children: [
            ColoredBox(
              color: start.bought.isEmpty && start.repeat == null ? ink : Colors.transparent,
              child: SafeArea(
                bottom: false,
                child: _Others(
                show: start.bought.isEmpty && start.repeat == null,
                onPick: (o) => leave(() => onOther(o)),
                  onClose: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            Expanded(
              child: GestureDetector(
                // The printer itself does not close when it is tapped.
                onTap: () {},
                behavior: HitTestBehavior.deferToChild,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Builder(
                      builder: (context) => SlideTransition(
                        position: Tween(begin: const Offset(0, .6), end: Offset.zero).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: MediaQuery.disableAnimationsOf(context)
                                ? const Threshold(0)
                                : const Cubic(.2, .9, .3, 1),
                            reverseCurve: Curves.easeIn,
                          ),
                        ),
                        child: Padding(
                          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
                          child: Till(
                            store: store,
                            start: start,
                            autofocus: true,
                            foot: 60,
                            onPrinted: (bill, undo) {
                              // Already on its way out if it was closed mid-print.
                              if (context.mounted &&
                                  (ModalRoute.of(context)?.isCurrent ?? false)) {
                                Navigator.of(context).pop();
                              }
                              onPrinted(bill, undo);
                            },
                            onDetails: (d) => leave(() => onDetails(d)),
                            onSkip: onSkip == null ? null : () => leave(onSkip!),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(
    opacity: CurvedAnimation(parent: animation, curve: const Interval(0, .5)),
    child: child,
  );
}

class _Others extends StatelessWidget {
  const _Others({required this.show, required this.onPick, required this.onClose});
  final bool show;
  final void Function(TillOther) onPick;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 8, 8, 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: !show
              ? const SizedBox()
              : Row(
                  children: [
                    for (final (o, glyph, label) in const [
                      (TillOther.chore, Glyph.check, 'Chore'),
                      (TillOther.shopping, Glyph.bag, 'Shopping'),
                      (TillOther.note, Glyph.note, 'Note'),
                      (TillOther.dress, Glyph.sticker, 'Stickers'),
                    ])
                      Expanded(
                        child: Press(
                          onTap: () => onPick(o),
                          label: 'Add instead: $label',
                          radius: 12,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Column(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(child: GlyphIcon(glyph, size: 23)),
                                ),
                                const SizedBox(height: 3),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    label,
                                    textScaler: MediaQuery.textScalerOf(
                                      context,
                                    ).clamp(maxScaleFactor: 1.2),
                                    style: Type.small.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(width: 6),
        IconPress(
          glyph: Glyph.close,
          label: 'Put the till away',
          color: Colors.white,
          onTap: onClose,
        ),
      ],
    ),
  );
}
