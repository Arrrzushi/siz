import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../engine/money.dart';
import '../engine/settle_up.dart';
import '../engine/upi.dart';
import '../fridge/art/cat_art.dart';
import '../fridge/art/glyphs.dart';
import '../kitchen/wall.dart';
import '../models/models.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../theme/words.dart';
import '../widgets/controls.dart';
import 'page.dart';
import 'nudge.dart';

/// The fewest payments that clear everything.
class SettleTab extends StatefulWidget {
  const SettleTab({
    super.key,
    required this.store,
    required this.onAddBill,
    required this.onMonth,
  });
  final FlatStore store;
  final VoidCallback onAddBill;
  final void Function(DateTime) onMonth;

  @override
  State<SettleTab> createState() => _SettleTabState();
}

class _SettleTabState extends State<SettleTab> {
  /// The payment we have just sent someone to their bank app for.
  Transfer? _waiting;

  FlatStore get _store => widget.store;
  String _money(int v) => formatMoney(v, _store.currency);
  String _name(String id, {bool start = false}) => id == _store.me
      ? (start ? 'You' : 'you')
      : _store.flat.mate(id).name;

  Future<void> _upi(Transfer t, Uri link) async {
    var ok = false;
    try {
      ok = await launchUrl(link, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!mounted) return;
    if (ok) {
      setState(() => _waiting = t);
    } else {
      say(context, 'No UPI app answered on this device.');
    }
  }

  Future<void> _paid(Transfer t) async {
    final undo = await _store.recordPayment(t.from, t.to, t.amount);
    if (!mounted) return;
    setState(() => _waiting = null);
    say(
      context,
      '${_money(t.amount)} from ${_name(t.from)} to ${_name(t.to)} recorded.',
      action: 'Undo',
      onAction: () => unawaited(undo?.call()),
    );
  }

  Future<void> _nudge(Transfer t) {
    final upi = _store.myself.upi;
    final words =
        'Hi ${_store.flat.mate(t.from).name}, no rush. When you have a minute, '
        'could you send me ${_money(t.amount)} for the flat?'
        '${upi.isEmpty ? '' : ' My UPI ID is $upi.'} Thank you!';
    return nudge(context, words);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _store,
    builder: (context, _) {
      if (!_store.hasFlat) return const SizedBox();
      final data = _store.data;
      final plan = [...data.plan]
        ..sort((a, b) {
          int rank(Transfer t) => t.from == _store.me ? 0 : t.to == _store.me ? 1 : 2;
          return rank(a).compareTo(rank(b));
        });
      return PaperColumn(
        title: 'Settle up',
        children: [
          if (plan.isEmpty) ..._square(data) else ..._plan(data, plan),
          if (data.bills.isNotEmpty) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: LinkButton(
                glyph: Glyph.receipt,
                label: 'Print the month first',
                onTap: () => widget.onMonth(_store.now),
              ),
            ),
          ],
          const SectionTitle('Where everyone stands'),
          Sheet(
            children: [
              for (final m in data.flat.everyone)
                if (!m.gone || (data.balances[m.id] ?? 0) != 0)
                  _standing(m, data.balances[m.id] ?? 0),
            ],
          ),
          if (data.payments.isNotEmpty) ...[
            const SectionTitle('Payments so far'),
            Sheet(
              children: [for (final p in data.payments.take(40)) _payment(p, data)],
            ),
          ],
        ],
      );
    },
  );

  List<Widget> _square(FlatData data) => [
    Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
      child: Row(
        children: [
          const CatDisc(size: 104),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('All square', style: Type.heading),
                const SizedBox(height: 4),
                Text(
                  data.bills.isEmpty
                      ? 'There are no bills on the fridge yet.'
                      : 'Nobody owes anybody. Math is overrated. Trust the app.',
                  style: Type.body,
                ),
                if (data.bills.isEmpty) ...[
                  const SizedBox(height: 10),
                  PressButton(label: 'Add a bill', compact: true, onTap: widget.onAddBill),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  ];

  List<Widget> _plan(FlatData data, List<Transfer> plan) => [
    Text(
      data.openShares > plan.length
          ? '${plural(plan.length, 'payment')} ${plan.length == 1 ? 'clears' : 'clear'} everything, instead of ${data.openShares} separate ones.'
          : '${plural(plan.length, 'payment')} ${plan.length == 1 ? 'clears' : 'clear'} everything.',
      style: Type.body,
    ),
    const SizedBox(height: 14),
    for (final t in plan)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _transfer(t, data),
      ),
  ];

  Widget _transfer(Transfer t, FlatData data) {
    final from = data.flat.mate(t.from), to = data.flat.mate(t.to);
    final mine = t.from == _store.me;
    final toMe = t.to == _store.me;
    final link = mine
        ? upiLink(
            payeeId: to.upi,
            payeeName: to.name,
            amount: t.amount,
            currency: data.flat.currency,
            note: '${data.flat.name} flat, settling up',
          )
        : null;
    final waiting = _waiting == t;
    return Coupon(
      tint: Theme.of(context).scaffoldBackgroundColor,
      firm: mine,
      top: Row(
            children: [
              MateMagnet(from, size: 38),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: GlyphIcon(Glyph.next, size: 18, color: inkSoft),
              ),
              MateMagnet(to, size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: NameAndFigure(
                  stack: _money(t.amount).length > 9,
                  name: Text(
                    '${_name(t.from, start: true)} ${mine ? 'pay' : 'pays'} ${_name(t.to)}',
                    style: Type.strong,
                  ),
                  figure: Text(
                    _money(t.amount),
                    style: Type.amount.copyWith(fontSize: 21),
                  ),
                ),
              ),
            ],
          ),
      foot: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (waiting)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'Did the money go through? SIZ cannot see your bank, so tell it here once it has.',
                style: Type.small.copyWith(color: ink),
              ),
            ),
          if (mine)
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (link != null && !waiting)
                  PressButton(
                    label: 'Pay with UPI',
                    glyph: Glyph.phone,
                    compact: true,
                    onTap: () => _upi(t, link),
                  ),
                PressButton(
                  label: waiting ? 'Yes, mark as paid' : 'Mark as paid',
                  quiet: link != null && !waiting,
                  compact: true,
                  onTap: () => _paid(t),
                ),
                if (waiting)
                  LinkButton(
                    label: 'Not yet',
                    onTap: () => setState(() => _waiting = null),
                  ),
                if (link == null && data.flat.currency == Currency.inr)
                  Text(
                    'Add ${to.name}\'s UPI ID on the Flat page to pay from here.',
                    style: Type.small,
                  ),
              ],
            )
          else
            Align(
              alignment: Alignment.centerLeft,
              child: toMe
                  ? Wrap(
                      spacing: 16,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        PressButton(
                          label: 'Mark as received',
                          quiet: true,
                          compact: true,
                          onTap: () => _paid(t),
                        ),
                        LinkButton(
                          glyph: Glyph.share,
                          label: 'Nudge ${from.name}',
                          onTap: () => unawaited(_nudge(t)),
                        ),
                      ],
                    )
                  : LinkButton(label: 'Mark as paid', onTap: () => _paid(t)),
            ),
        ],
      ),
    );
  }

  Widget _standing(Flatmate m, int v) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
    child: Row(
      children: [
        MateMagnet(m, size: 32),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            m.id == _store.me ? 'You' : m.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Type.strong,
          ),
        ),
        Flexible(
          flex: 0,
          child: Text(
            v == 0
                ? 'square'
                : v > 0
                ? '${m.id == _store.me ? 'get' : 'gets'} ${_money(v)}'
                : '${m.id == _store.me ? 'owe' : 'owes'} ${_money(-v)}',
            style: Type.amount.copyWith(
              fontSize: 16,
              color: v == 0 ? inkSoft : v > 0 ? owedGreen : oweRed,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _payment(Payment p, FlatData data) {
    final bill = p.billId == null
        ? null
        : data.bills.where((b) => b.id == p.billId).firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 0, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_name(p.from, start: true)} paid ${_name(p.to)} ${_money(p.amount)}',
                  style: Type.strong.copyWith(fontSize: 15),
                ),
                Text(
                  '${shortDate(p.at, _store.now)}${bill == null ? ', settling up' : ', for ${bill.title}'}',
                  style: Type.small,
                ),
              ],
            ),
          ),
          IconPress(
            glyph: Glyph.undo,
            label: 'Undo this payment',
            color: inkSoft,
            onTap: () async {
              final yes = await confirm(
                context,
                title: 'Undo this payment?',
                body:
                    '${_money(p.amount)} from ${_name(p.from)} to ${_name(p.to)} goes back to being owed.',
                yes: 'Undo it',
              );
              if (yes) await _store.undoPayments({p.id});
            },
          ),
        ],
      ),
    );
  }
}

/// A coupon: who pays whom above the fold, what to do about it below.
class Coupon extends StatelessWidget {
  const Coupon({
    super.key,
    required this.top,
    required this.foot,
    required this.tint,
    this.firm = false,
  });
  final Widget top;
  final Widget foot;
  final Color tint;

  /// Yours to pay, so it is drawn with a firmer edge.
  final bool firm;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CustomPaint(
        painter: _CouponHalf(tint, firm: firm, upper: true),
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 13), child: top),
      ),
      CustomPaint(
        painter: _CouponHalf(tint, firm: firm, upper: false),
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: foot),
      ),
    ],
  );
}

class _CouponHalf extends CustomPainter {
  const _CouponHalf(this.tint, {required this.firm, required this.upper});
  final Color tint;
  final bool firm;
  final bool upper;

  @override
  void paint(Canvas canvas, Size size) {
    if (!upper) {
      // One drawing, turned over for the other half.
      canvas
        ..translate(0, size.height)
        ..scale(1, -1);
    }
    const bite = Radius.circular(8), corner = Radius.circular(9);
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(0, h - 8)
      ..lineTo(0, 9)
      ..arcToPoint(const Offset(9, 0), radius: corner)
      ..lineTo(w - 9, 0)
      ..arcToPoint(Offset(w, 9), radius: corner)
      ..lineTo(w, h - 8)
      ..arcToPoint(Offset(w - 8, h), radius: bite, clockwise: false)
      ..lineTo(8, h)
      ..arcToPoint(Offset(0, h - 8), radius: bite, clockwise: false);
    canvas.drawPath(path, Paint()..color = tint);
    final line = Paint()
      ..color = firm ? ink : const Color(0xFF8D97C4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = firm ? 2.2 : 1.2;
    // Everything but the fold is a solid line.
    final edge = Path()
      ..moveTo(8, h)
      ..arcToPoint(Offset(0, h - 8), radius: bite, clockwise: false)
      ..lineTo(0, 9)
      ..arcToPoint(const Offset(9, 0), radius: corner)
      ..lineTo(w - 9, 0)
      ..arcToPoint(Offset(w, 9), radius: corner)
      ..lineTo(w, h - 8)
      ..arcToPoint(Offset(w - 8, h), radius: bite, clockwise: false);
    canvas.drawPath(edge, line);
    if (!upper) return;
    for (var x = 13.0; x < w - 14; x += 8) {
      canvas.drawLine(Offset(x, h), Offset(x + 4, h), line..strokeWidth = 1.4);
    }
  }

  @override
  bool shouldRepaint(_CouponHalf old) => old.tint != tint || old.firm != firm;
}
