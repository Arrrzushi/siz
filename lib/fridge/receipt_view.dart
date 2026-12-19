import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:url_launcher/url_launcher.dart';

import '../engine/money.dart';
import '../data/device_box.dart';
import '../door/note_editor.dart';
import '../engine/upi.dart';
import '../models/models.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../widgets/controls.dart';
import 'art/glyphs.dart';
import 'receipt.dart';
import 'tear.dart';
import '../platform/haptics.dart';
import '../platform/photos.dart';
import '../platform/sounds.dart';
import 'darkroom.dart';

/// Takes a receipt off the door to read it, and to tear its stub.
Future<void> showReceipt(
  BuildContext context,
  FlatStore store,
  Bill bill, {
  required void Function(Bill) onEdit,
}) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    opaque: false,
    barrierDismissible: true,
    barrierLabel: 'Put the receipt back',
    barrierColor: const Color(0x991F2766),
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (context, a, b) =>
        Material(
          type: MaterialType.transparency,
          child: ReceiptView(store: store, billId: bill.id, onEdit: onEdit),
        ),
    transitionsBuilder: (context, a, b, child) {
      if (MediaQuery.disableAnimationsOf(context)) {
        return FadeTransition(opacity: a, child: child);
      }
      final t = CurvedAnimation(
        parent: a,
        curve: const Cubic(.2, 1.1, .3, 1),
        reverseCurve: Curves.easeIn,
      );
      return FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: const Interval(0, .5)),
        child: ScaleTransition(
          scale: Tween(begin: .72, end: 1.0).animate(t),
          child: child,
        ),
      );
    },
  ),
);

class ReceiptView extends StatefulWidget {
  const ReceiptView({
    super.key,
    required this.store,
    required this.billId,
    required this.onEdit,
  });
  final FlatStore store;
  final String billId;
  final void Function(Bill) onEdit;

  @override
  State<ReceiptView> createState() => _ReceiptViewState();
}

class _ReceiptViewState extends State<ReceiptView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  TearState? _tear;
  String _key = '';
  bool _tearing = false;
  bool _askedBank = false;
  int _holes = 0;
  Undo? _undo;

  FlatStore get _store => widget.store;
  Bill? get _bill => _store.hasFlat
      ? _store.data.bills.where((b) => b.id == widget.billId).firstOrNull
      : null;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tear?.dispose();
    super.dispose();
  }

  void _wake() {
    if (!_ticker.isActive) {
      _last = Duration.zero;
      unawaited(_ticker.start());
    }
  }

  void _tick(Duration now) {
    final dt = _last == Duration.zero ? 1 / 60 : (now - _last).inMicroseconds / 1e6;
    _last = now;
    final t = _tear;
    if (t == null) return _ticker.stop();
    final moving = t.step(dt);
    _tickHoles();
    if (t.ripped && !_tearing) _finish();
    if (t.stubGone && _tearing) {
      _tearing = false;
      setState(() {});
    }
    if (!moving) _ticker.stop();
  }

  void _tickHoles() {
    final n = _tear!.holesTorn;
    if (n > _holes) {
      Haptics.tick();
      Sounds.play(Sound.hole, level: .6 + math.Random().nextDouble() * .4);
    }
    _holes = n;
  }

  /// The stub is off: that is what marks the share as paid.
  Future<void> _finish() async {
    _tearing = true;
    Haptics.medium();
    Sounds.play(Sound.rip);
    final bill = _bill;
    if (bill == null) return;
    final undo = await _store.tearStub(bill);
    if (mounted) setState(() => _undo = undo);
  }

  /// Tore too soon: the payment goes, and the receipt is whole again.
  Future<void> _stickBack() async {
    final undo = _undo;
    if (undo == null) return;
    await undo();
    if (!mounted) return;
    setState(() {
      _undo = null;
      _tearing = false;
      _askedBank = false;
      // Forget the torn sheet, so a fresh one is hung up.
      _tear?.dispose();
      _tear = null;
      _key = '';
    });
  }

  void _tearWithButton() {
    final t = _tear;
    if (t == null || t.ripped) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      t
        ..rip(Offset.zero)
        ..fallen = 1000;
      unawaited(_finish().then((_) {
        if (mounted) setState(() => _tearing = false);
      }));
    } else {
      t.tearForMe();
      _wake();
    }
  }

  Future<void> _upi(Uri link) async {
    var ok = false;
    try {
      ok = await launchUrl(link, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!mounted) return;
    if (ok) {
      setState(() => _askedBank = true);
    } else {
      say(context, 'No UPI app answered on this device.');
    }
  }

  Future<void> _attach(Bill bill) async {
    try {
      final p = await pickPhoto(camera: hasCamera);
      if (p == null) return;
      await _store.device.add(
        Photo(
          id: newId(),
          flat: _store.flat.id,
          width: p.width,
          height: p.height,
          bill: bill.id,
        ),
        p.bytes,
      );
    } on PhotoProblem catch (e) {
      if (mounted) say(context, e.message);
    } catch (_) {
      if (mounted) say(context, 'There was no room on this device to keep that photo.');
    }
  }

  Future<void> _delete(Bill bill) async {
    final sure = await confirm(
      context,
      title: 'Bin this receipt?',
      body: bill.cleared.isEmpty
          ? '${bill.title} comes off the fridge and out of everyone\'s total.'
          : '${bill.title} and the payments made against it come out of everyone\'s total.',
      yes: 'Bin it',
    );
    if (!sure || !mounted) return;
    final messenger = context;
    final undo = await _store.deleteBill(bill);
    if (!messenger.mounted) return;
    say(messenger, '${bill.title} deleted.', action: 'Undo', onAction: () => unawaited(undo()));
    Navigator.pop(messenger);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _store,
    builder: (context, _) {
      final bill = _bill;
      if (bill == null) return const SizedBox();
      return _body(context, bill);
    },
  );

  Widget _body(BuildContext context, Bill bill) {
    final media = MediaQuery.of(context);
    final flat = _store.flat;
    final text = ReceiptText.of(bill, flat, me: _store.me, now: _store.now);
    final zoom = (media.textScaler.scale(16) / 16).clamp(1.0, 1.3);
    final width = math.min(312.0 * zoom, media.size.width - 44);
    // Keep the falling stub on screen before redrawing the receipt with ticks.
    if (!_tearing && '$width${text.key}' != _key) {
      _key = '$width${text.key}';
      final wasTorn = _tear?.ripped ?? false;
      _tear?.dispose();
      final payer = flat.mate(bill.paidBy);
      _tear = TearState(
        ReceiptSheet(text, width: width, large: true, zoom: zoom),
        media.devicePixelRatio.clamp(1.5, 3).toDouble(),
        plastic: plasticOf(payer.tint),
        initial: payer.initial,
      );
      if (wasTorn && !media.disableAnimations) _tear!.hang.spin = .5;
      _holes = 0;
      _wake();
    }
    final tear = _tear!;
    final mine = bill.open[_store.me];
    final owedToMe = bill.paidBy == _store.me && !bill.isSettled;
    final payer = flat.mate(bill.paidBy);
    final link = mine == null
        ? null
        : upiLink(
            payeeId: payer.upi,
            payeeName: payer.name,
            amount: mine,
            currency: flat.currency,
            note: bill.title,
          );
    final net = _store.data.balances[_store.me] ?? 0;
    final photo = _store.device.receiptFor(bill.id);
    const top = 34.0;
    final pin = Offset(width / 2 + 22, top + tear.sheet.pin.dy);

    return SafeArea(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => Navigator.pop(context),
        child: Center(
          child: SingleChildScrollView(
            clipBehavior: Clip.none,
            physics: _tearing ? const NeverScrollableScrollPhysics() : null,
            child: GestureDetector(
              onTap: () {},
              child: SizedBox(
                width: width + 44,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: top + tear.sheet.height + 16,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: Semantics(
                              label: _readOut(text),
                              child: CustomPaint(
                                painter: TearPainter(tear, pin: pin),
                              ),
                            ),
                          ),
                          if (text.hasStub)
                            Positioned(
                              left: 0,
                              right: 0,
                              top: top + tear.sheet.bodyHeight - 10,
                              height: tear.sheet.stubHeight + 40,
                              child: MouseRegion(
                                cursor: SystemMouseCursors.grab,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onVerticalDragStart: (_) => _wake(),
                                  onVerticalDragUpdate: (d) {
                                    tear.drag(d.delta);
                                    _tickHoles();
                                    _wake();
                                  },
                                  onVerticalDragEnd: (_) => tear.letGo(),
                                ),
                              ),
                            ),
                          if (photo != null)
                            Positioned(
                              right: 2,
                              top: top + 6,
                              child: _ClippedPhoto(
                                photo: photo,
                                room: Darkroom.of(_store.device),
                                onTap: () => unawaited(lookAtPhoto(context, _store, photo)),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 22),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (text.hasStub) ...[
                            Text(
                              _askedBank
                                  ? 'Did the money go through? SIZ cannot see your bank, so tear the stub once it has.'
                                  : owedToMe
                                  ? 'Pull the stub down once ${_names(bill)} paid you back.'
                                  : 'Paid ${payer.name}? Pull the stub down to tear it off.',
                              style: Type.small.copyWith(color: ink),
                            ),
                            if (mine != null && net >= 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  'Counting every bill, you do not owe anyone right now. You can leave this one for settle up.',
                                  style: Type.small,
                                ),
                              ),
                            const SizedBox(height: 12),
                            if (link != null && !_askedBank) ...[
                              PressButton(
                                label: 'Pay ${formatMoney(mine!, flat.currency)} with UPI',
                                glyph: Glyph.phone,
                                wide: true,
                                onTap: () => _upi(link),
                              ),
                              const SizedBox(height: 10),
                            ],
                            PressButton(
                              label: owedToMe ? 'Mark as received' : 'Mark as paid',
                              quiet: link != null && !_askedBank,
                              wide: true,
                              onTap: _tearWithButton,
                            ),
                            const SizedBox(height: 4),
                          ] else
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                bill.isSettled
                                    ? 'Everyone has paid their share.'
                                    : mine == null && !bill.shares.containsKey(_store.me)
                                    ? 'You are not part of this bill.'
                                    : 'Your share is paid. Waiting on ${_names(bill)}.',
                                style: Type.small.copyWith(color: ink),
                              ),
                            ),
                          Wrap(
                            spacing: 18,
                            children: [
                              if (_undo != null)
                                LinkButton(
                                  label: 'Stick the stub back on',
                                  onTap: () => unawaited(_stickBack()),
                                ),
                              if (photo == null)
                                LinkButton(
                                  label: 'Add a photo',
                                  onTap: () => unawaited(_attach(bill)),
                                ),
                              if (bill.cleared.isEmpty)
                                LinkButton(
                                  label: 'Edit',
                                  onTap: () {
                                    Navigator.pop(context);
                                    widget.onEdit(bill);
                                  },
                                ),
                              LinkButton(
                                label: 'Delete',
                                color: oweRed,
                                onTap: () => _delete(bill),
                              ),
                              LinkButton(
                                label: 'Back to the fridge',
                                onTap: () => Navigator.pop(context),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _names(Bill bill) {
    final n = [
      for (final id in bill.open.keys)
        if (id != _store.me) _store.flat.mate(id).name,
    ];
    if (n.length == 1) return '${n.first}${bill.paidBy == _store.me ? ' has' : ''}';
    final joined = '${n.take(n.length - 1).join(', ')} and ${n.last}';
    return bill.paidBy == _store.me ? '$joined have' : joined;
  }

  String _readOut(ReceiptText t) =>
      'Receipt. ${t.title}, ${t.date}, ${t.payer}. '
      '${t.lines.map((l) => '${l.left} ${l.right}${l.ticked ? ', paid' : ''}').join('. ')}. '
      'Total ${t.total}. ${t.note} ${t.hasStub ? '${t.stubLabel} ${t.stubAmount}.' : ''}';
}

/// The paper receipt it came from, held on with a paper clip.
class _ClippedPhoto extends StatelessWidget {
  const _ClippedPhoto({required this.photo, required this.room, required this.onTap});
  final Photo photo;
  final Darkroom room;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: .06,
    child: Press(
      onTap: onTap,
      label: 'Photo of the receipt',
      hint: 'Look at it',
      radius: 4,
      child: SizedBox(
        width: 76,
        height: 98,
        child: ListenableBuilder(
          listenable: room,
          builder: (context, _) => CustomPaint(painter: _ClipPainter(room[photo])),
        ),
      ),
    ),
  );
}

class _ClipPainter extends CustomPainter {
  const _ClipPainter(this.image);
  final ui.Image? image;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTRB(0, 10, size.width, size.height);
    canvas.drawRect(
      r.translate(2, 4),
      Paint()
        ..color = const Color(0x59101440)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawRect(r, Paint()..color = Colors.white);
    final hole = r.deflate(4);
    canvas.drawRect(hole, Paint()..color = const Color(0xFFD5DAE6));
    if (image case final image?) {
      final from = Size(image.width.toDouble(), image.height.toDouble());
      final fit = applyBoxFit(BoxFit.cover, from, hole.size);
      canvas.drawImageRect(
        image,
        Alignment.center.inscribe(fit.source, Offset.zero & from),
        hole,
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    final wire = Path()
      ..moveTo(20, 26)
      ..lineTo(20, 7)
      ..arcToPoint(const Offset(32, 7), radius: const Radius.circular(6))
      ..lineTo(32, 32)
      ..arcToPoint(const Offset(23.5, 32), radius: const Radius.circular(4.2))
      ..lineTo(23.5, 12);
    for (final (c, w) in const [(Color(0xFF59647A), 3.4), (Color(0xFFDCE3EA), 2.0)]) {
      canvas.drawPath(
        wire,
        Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_ClipPainter old) => old.image != image;
}
