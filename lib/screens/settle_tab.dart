import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../engine/money.dart';
import '../engine/settle_up.dart';
import '../engine/upi.dart';
import '../fridge/art/cat_art.dart';
import '../fridge/art/glyphs.dart';
import '../models/models.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../theme/words.dart';
import '../widgets/controls.dart';
import 'page.dart';

/// The fewest payments that clear everything.
class SettleTab extends StatefulWidget {
  const SettleTab({super.key, required this.store, required this.onAddBill});
  final FlatStore store;
  final VoidCallback onAddBill;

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
      return PlainPage(
        title: 'Settle up',
        children: [
          if (plan.isEmpty) ..._square(data) else ..._plan(data, plan),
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
    Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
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
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: mine ? Border.all(color: ink, width: 2.4) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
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
          if (mine || toMe) const SizedBox(height: 12),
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
                  ? PressButton(
                      label: 'Mark as received',
                      quiet: true,
                      compact: true,
                      onTap: () => _paid(t),
                    )
                  : LinkButton(label: 'Mark as paid', onTap: () => _paid(t)),
            ),
        ],
      ),
    );
  }

  Widget _standing(Flatmate m, int v) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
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
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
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
