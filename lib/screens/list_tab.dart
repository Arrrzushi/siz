import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/chore_rota.dart';
import '../engine/money.dart';
import '../fridge/art/chore_art.dart';
import '../fridge/art/glyphs.dart';
import '../fridge/art/grocery_art.dart';
import '../fridge/art/vector_art.dart';
import '../kitchen/wall.dart';
import '../models/models.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../theme/words.dart';
import '../widgets/controls.dart';
import 'page.dart';
import 'nudge.dart';

enum ListPart { bills, chores, shopping }

enum _Show { all, owe, owed, settled }

/// The same fridge, in order. This is the tool for when there are sixty bills.
class ListTab extends StatefulWidget {
  const ListTab({
    super.key,
    required this.store,
    required this.onBill,
    required this.onChore,
    required this.onAddBill,
    required this.onAddChore,
    required this.onPart,
    required this.onMonth,
    required this.onRepeat,
    required this.onShoppingBill,
    this.part = ListPart.bills,
    this.showParts = true,
  });
  final FlatStore store;
  final void Function(Bill) onBill;
  final void Function(Chore) onChore;
  final VoidCallback onAddBill;
  final VoidCallback onAddChore;
  final ValueChanged<ListPart> onPart;
  final void Function(DateTime) onMonth;
  final void Function(Repeat) onRepeat;
  final VoidCallback onShoppingBill;
  final ListPart part;

  /// Off when something else on the screen picks the part.
  final bool showParts;

  @override
  State<ListTab> createState() => _ListTabState();
}

class _ListTabState extends State<ListTab> {
  _Show _show = _Show.all;
  final _search = TextEditingController();
  final _add = TextEditingController();

  FlatStore get _store => widget.store;

  @override
  void dispose() {
    _search.dispose();
    _add.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _store,
    builder: (context, _) {
      if (!_store.hasFlat) return const SizedBox();
      final part = widget.part;
      return PaperPage(
        title: widget.showParts
            ? 'Everything on the fridge'
            : switch (part) {
                ListPart.bills => 'Bills',
                ListPart.chores => 'Chores',
                ListPart.shopping => 'Shopping',
              },
        slivers: [
          if (widget.showParts)
            _box(
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Segments<ListPart>(
                  options: const {
                    ListPart.bills: 'Bills',
                    ListPart.chores: 'Chores',
                    ListPart.shopping: 'Shopping',
                  },
                  value: part,
                  onChanged: widget.onPart,
                ),
              ),
            ),
          ...switch (part) {
            ListPart.bills => _bills(),
            ListPart.chores => _chores(),
            ListPart.shopping => _shopping(),
          },
        ],
      );
    },
  );

  SliverToBoxAdapter _box(Widget child) => SliverToBoxAdapter(child: child);

  // Bills --------------------------------------------------------------------

  List<Widget> _bills() {
    final me = _store.me;
    final words = _search.text.trim().toLowerCase();
    bool keep(Bill b) {
      final ok = switch (_show) {
        _Show.all => true,
        _Show.owe => b.open.containsKey(me),
        _Show.owed => b.paidBy == me && !b.isSettled,
        _Show.settled => b.isSettled,
      };
      if (!ok || words.isEmpty) return ok;
      return '${b.title} ${b.note} ${_store.flat.mate(b.paidBy).name}'
          .toLowerCase()
          .contains(words);
    }

    final all = _store.data.bills;
    final bills = all.where(keep).toList();
    if (all.isEmpty) {
      return [
        _box(
          _Empty(
            title: 'No bills yet',
            body: 'Put the first one up and SIZ works out who owes what.',
            button: 'Add a bill',
            onTap: widget.onAddBill,
          ),
        ),
      ];
    }
    final months = <String, List<Bill>>{};
    for (final b in bills) {
      months.putIfAbsent(monthTitle(b.on, _store.now), () => []).add(b);
    }
    return [
      _box(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Field(
              controller: _search,
              semantic: 'Search bills',
              hint: 'Search ${plural(all.length, 'bill')}',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 2,
              children: [
                for (final (s, label) in const [
                  (_Show.all, 'All'),
                  (_Show.owe, 'You owe'),
                  (_Show.owed, 'Owed to you'),
                  (_Show.settled, 'Settled'),
                ])
                  _Chip(
                    label: label,
                    on: _show == s,
                    onTap: () => setState(() => _show = s),
                  ),
              ],
            ),
            if (bills.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: Text(
                  words.isNotEmpty
                      ? 'Nothing matches "${_search.text.trim()}".'
                      : 'Nothing here right now.',
                  style: Type.body,
                ),
              ),
          ],
        ),
      ),
      if (_show == _Show.all && words.isEmpty && _store.data.repeats.isNotEmpty) ...[
        _box(const SectionTitle('Comes round by itself')),
        _box(
          Sheet(
            children: [
              for (final r in _store.data.repeats)
                _RepeatRow(repeat: r, store: _store, onTap: () => widget.onRepeat(r)),
            ],
          ),
        ),
      ],
      for (final m in months.entries) ...[
        _box(
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.key, style: Type.heading),
                      Text(
                        '${formatMoney(m.value.fold(0, (a, b) => a + b.amount), _store.currency)} in all',
                        style: Type.small,
                      ),
                    ],
                  ),
                ),
                if (_show == _Show.all && words.isEmpty)
                  LinkButton(
                    glyph: Glyph.receipt,
                    label: 'Print ${m.key.split(' ').first}',
                    onTap: () => widget.onMonth(m.value.first.on),
                  ),
              ],
            ),
          ),
        ),
        SliverList.builder(
          itemCount: m.value.length,
          itemBuilder: (context, i) => _Strip(
            first: i == 0,
            last: i == m.value.length - 1,
            child: _BillRow(
              bill: m.value[i],
              store: _store,
              onTap: () => widget.onBill(m.value[i]),
            ),
          ),
        ),
      ],
    ];
  }

  // Chores -------------------------------------------------------------------

  List<Widget> _chores() {
    final chores = _store.data.chores;
    if (chores.isEmpty) {
      return [
        _box(
          _Empty(
            title: 'No chores yet',
            body: 'Add one and it goes round the flat by itself, heaviest jobs counted.',
            button: 'Add a chore',
            onTap: widget.onAddChore,
          ),
        ),
      ];
    }
    final effort = effortByPerson(
      _store.flat.mates.map((m) => m.id),
      _store.data.effort.map((e) => e.entry),
      now: _store.now,
      headStart: {for (final m in _store.flat.mates) m.id: m.headStart},
    );
    final most = effort.values.fold(1, math.max);
    return [
      _box(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Sheet(
              children: [
                for (final c in chores)
                  _ChoreRow(
                    chore: c,
                    store: _store,
                    onTap: () => widget.onChore(c),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: PressButton(
                label: 'Add a chore',
                glyph: Glyph.plus,
                quiet: true,
                compact: true,
                onTap: widget.onAddChore,
              ),
            ),
            const SectionTitle('Who has done what'),
            Sheet(
              children: [
                for (final m in _store.flat.mates)
                  Semantics(
                    label: '${m.name}, ${plural(effort[m.id]!, 'point')}',
                    excludeSemantics: true,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
                      child: Row(
                        children: [
                          MateMagnet(m, size: 30),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 84,
                            child: Text(
                              m.id == _store.me ? 'You' : m.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Type.strong.copyWith(fontSize: 15),
                            ),
                          ),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: math.max(.02, effort[m.id]! / most),
                                child: Container(
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: plasticOf(m.tint).face,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 26,
                            child: Text(
                              '${effort[m.id]}',
                              textAlign: TextAlign.right,
                              style: Type.amount.copyWith(fontSize: 16),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Effort points from the last 8 weeks. The lowest score gets the next chore.',
              style: Type.small,
            ),
          ],
        ),
      ),
    ];
  }

  // Shopping -----------------------------------------------------------------

  void _addItem() {
    final t = _add.text.trim();
    if (t.isEmpty) return;
    unawaited(_store.addShopping(t));
    _add.clear();
  }

  List<Widget> _shopping() {
    final items = [
      ..._store.data.shopping.where((i) => !i.bought),
      ..._store.data.shopping.where((i) => i.bought),
    ];
    final bought = items.where((i) => i.bought).toList();
    return [
      _box(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Field(
                    controller: _add,
                    semantic: 'Add to the shopping list',
                    hint: 'Milk, eggs, coriander',
                    max: 40,
                    onSubmit: (_) => _addItem(),
                  ),
                ),
                const SizedBox(width: 8),
                PressButton(label: 'Add', compact: true, onTap: _addItem),
              ],
            ),
            const SizedBox(height: 12),
            if (bought.isNotEmpty) ...[
              _MakeBill(bought: bought, onTap: widget.onShoppingBill),
              const SizedBox(height: 14),
            ],
            if (items.isEmpty)
              const Text(
                'Nothing on the list. Whatever you add stands on a shelf inside the fridge.',
                style: Type.body,
              )
            else
              Sheet(
                children: [
                  for (final i in items)
                    Press(
                      onTap: () => unawaited(_store.toggleBought(i)),
                      label: i.name,
                      toggled: i.bought,
                      radius: 4,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                        child: Row(
                          children: [
                            ArtIcon(groceryArt(i.name), size: 38),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    i.name,
                                    style: Type.strong.copyWith(
                                      color: i.bought ? inkSoft : ink,
                                      decoration: i.bought
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                  Text(
                                    i.bought
                                        ? 'Bought by ${_who(i.boughtBy!)}'
                                        : 'Asked for by ${_who(i.addedBy)}',
                                    style: Type.small,
                                  ),
                                ],
                              ),
                            ),
                            CheckMark(on: i.bought),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    ];
  }

  String _who(String id) => id == _store.me ? 'you' : _store.flat.mate(id).name;
}

class _Strip extends StatelessWidget {
  const _Strip({required this.first, required this.last, required this.child});
  final bool first;
  final bool last;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final firm = ledger.border!.top;
    const faint = BorderSide(color: ruleBlue);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: first ? firm : BorderSide.none, bottom: last ? firm : faint),
      ),
      child: child,
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    selected: on,
    label: label,
    radius: 18,
    child: SizedBox(
      height: 46,
      child: Center(
        widthFactor: 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: on ? ink : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: on ? ink : const Color(0xFF8A90B5), width: 1.5),
          ),
          child: Text(
            label,
            style: Type.strong.copyWith(
              fontSize: 14,
              height: 1.15,
              color: on ? Colors.white : ink,
            ),
          ),
        ),
      ),
    ),
  );
}

class _BillRow extends StatelessWidget {
  const _BillRow({required this.bill, required this.store, required this.onTap});
  final Bill bill;
  final FlatStore store;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final me = store.me;
    final c = store.currency;
    final payer = store.flat.mate(bill.paidBy);
    final mine = bill.open[me];
    final (text, color) = bill.isSettled
        ? ('settled', inkSoft)
        : bill.paidBy == me
        ? ('you get ${formatMoney(bill.openTotal, c)}', owedGreen)
        : mine != null
        ? ('you owe ${formatMoney(mine, c)}', oweRed)
        : bill.shares.containsKey(me)
        ? ('your share is paid', inkSoft)
        : ('not your bill', inkSoft);
    return Press(
      onTap: onTap,
      radius: 4,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 11, 4, 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: MateMagnet(payer, size: 34),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: NameAndFigure(
                name: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(bill.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Type.strong),
                    Text(
                      '${bill.paidBy == me ? 'You' : payer.name} paid on ${shortDate(bill.on, store.now)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Type.small,
                    ),
                  ],
                ),
                figure: Column(
                  crossAxisAlignment: bigText(context)
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.end,
                  children: [
                    Text(formatMoney(bill.amount, c), style: Type.amount),
                    Text(
                      text,
                      textAlign: bigText(context) ? TextAlign.left : TextAlign.right,
                      style: Type.small.copyWith(color: color, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoreRow extends StatelessWidget {
  const _ChoreRow({required this.chore, required this.store, required this.onTap});
  final Chore chore;
  final FlatStore store;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final who = store.flat.mate(chore.isDone ? chore.doneBy! : chore.turn);
    final name = who.id == store.me ? 'You' : who.name;
    final late = !chore.isDone && daysBetween(store.now, chore.due) < 0;
    final next = chore.rota.length > 1
        ? store.comingTurns(
            choreId: chore.id,
            people: chore.rota,
            points: chore.points,
            count: 1,
          ).first
        : null;
    final row = Row(
      children: [
        Expanded(
          child: Press(
            onTap: onTap,
            hint: 'Edit',
            radius: 4,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
              child: Row(
                children: [
                  ArtIcon(choreKind(chore.art).art, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(chore.name, style: Type.strong),
                        Text(
                          chore.isDone
                              ? '$name did it${next == null ? '' : '. ${next == store.me ? 'You are' : '${store.flat.mate(next).name} is'} next'}'
                              : '$name, ${dueWords(chore.due, store.now)}',
                          style: Type.small.copyWith(
                            color: late ? oweRed : inkSoft,
                            fontWeight: late ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                        Text(
                          '${plural(chore.points, 'point')}, ${everyWords(chore.everyDays)}',
                          style: Type.small,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Press(
          onTap: () => unawaited(store.flipChore(chore)),
          label: chore.isDone ? '${chore.name}, done. Undo' : 'Mark ${chore.name} as done',
          toggled: chore.isDone,
          radius: 10,
          child: SizedBox(
            width: 50,
            height: 58,
            child: Align(
              alignment: const Alignment(.7, 0),
              child: CheckMark(on: chore.isDone),
            ),
          ),
        ),
      ],
    );
    if (!late || who.id == store.me) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.only(left: 58, bottom: 6),
          child: LinkButton(
            glyph: Glyph.share,
            label: 'Nudge ${who.name}',
            onTap: () => unawaited(
              nudge(
                context,
                'Hi ${who.name}, "${chore.name}" is waiting for you on the fridge. '
                'Whenever you have a minute. Thank you!',
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({
    required this.title,
    required this.body,
    required this.button,
    required this.onTap,
  });
  final String title;
  final String body;
  final String button;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Type.heading),
        const SizedBox(height: 6),
        Text(body, style: Type.body),
        const SizedBox(height: 16),
        PressButton(label: button, glyph: Glyph.plus, onTap: onTap),
      ],
    ),
  );
}

/// The trip to the shop, about to become a bill.
class _MakeBill extends StatelessWidget {
  const _MakeBill({required this.bought, required this.onTap});
  final List<ShoppingItem> bought;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(
      color: Theme.of(context).scaffoldBackgroundColor,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Wrap(
      spacing: 14,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Text(
          '${listNames([for (final i in bought) i.name], show: 3)} bought. Who paid?',
          style: Type.strong.copyWith(fontSize: 15),
        ),
        PressButton(
          label: 'Make the bill',
          glyph: Glyph.receipt,
          compact: true,
          onTap: onTap,
        ),
      ],
    ),
  );
}

class _RepeatRow extends StatelessWidget {
  const _RepeatRow({required this.repeat, required this.store, required this.onTap});
  final Repeat repeat;
  final FlatStore store;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = repeat;
    final payer = store.flat.mate(r.paidBy);
    final waiting = store.slips.any((s) => s.id == r.id);
    return Press(
      onTap: onTap,
      hint: 'Change or stop it',
      radius: 4,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
        child: Row(
          children: [
            MateMagnet(payer, size: 34),
            const SizedBox(width: 12),
            Expanded(
              child: NameAndFigure(
                name: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Type.strong),
                    Text(
                      waiting
                          ? 'Waiting for its amount'
                          : 'Next on ${shortDate(r.next, r.next)}, ${r.every.label.toLowerCase()}',
                      style: Type.small.copyWith(
                        color: waiting ? oweRed : inkSoft,
                        fontWeight: waiting ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                figure: r.ask
                    ? Text('asks each time', style: Type.small)
                    : Text(formatMoney(r.amount, store.currency), style: Type.amount),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
