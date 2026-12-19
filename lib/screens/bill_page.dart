import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/money.dart';
import '../engine/quick_add.dart' show Every;
import '../engine/split.dart';
import '../fridge/art/glyphs.dart';
import '../models/models.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../theme/words.dart';
import '../till/composer.dart' show TillDraft;
import '../widgets/controls.dart';
import 'page.dart';

/// Add or edit a bill. The split is worked out live, to the last paisa.
class BillPage extends StatefulWidget {
  const BillPage({super.key, required this.store, this.bill, this.draft});
  final FlatStore store;
  final Bill? bill;

  /// Carries on from what was typed at the till.
  final TillDraft? draft;

  @override
  State<BillPage> createState() => _BillPageState();
}

class _BillPageState extends State<BillPage> {
  late final Bill? _old = widget.bill;
  late final TillDraft? _draft = widget.draft;
  late final String _id = _old?.id ?? newId();
  late final _amount = TextEditingController(
    text: switch (_old?.amount ?? _draft?.amount) {
      final v? => formatMoney(v, _c, symbol: false),
      null => '',
    },
  );
  late final _title = TextEditingController(text: _old?.title ?? _draft?.title ?? '');
  late final _note = TextEditingController(text: _old?.note ?? _draft?.note ?? '');
  late String _payer = _old?.paidBy ?? _draft?.payer ?? _store.me;
  late DateTime _on = _old?.on ?? _draft?.on ?? _store.now;
  late Every? _every = _draft?.every;
  bool _ask = false;
  late SplitMode _mode = _old?.mode ?? _draft?.mode ?? SplitMode.equal;
  late final Set<String> _in = {
    ...?_old?.shares.keys.where(
      (id) => _old.mode == SplitMode.equal || (_old.shares[id] ?? 0) > 0,
    ),
    if (_old == null) ...?_draft?.people,
    if (_old == null && _draft == null) ..._mates.map((m) => m.id),
  };
  late final Map<String, TextEditingController> _fields = {
    for (final m in _mates) m.id: TextEditingController(),
  };
  late final Map<String, int> _shareCount = {
    for (final m in _mates)
      m.id: switch ((_old?.mode ?? _draft?.mode, _old?.values ?? _draft?.values)) {
        (SplitMode.shares, final v?) => v[m.id] ?? 0,
        _ => 1,
      },
  };
  bool _tried = false;

  FlatStore get _store => widget.store;
  Currency get _c => _store.currency;

  /// People who moved out still show on their own old bills.
  late final List<Flatmate> _mates = [
    for (final m in _store.flat.everyone)
      if (!m.gone || (_old?.shares.containsKey(m.id) ?? false)) m,
  ];

  @override
  void initState() {
    super.initState();
    if (_old != null) {
      _fillFields(_old.mode, _old.values);
    } else if (_draft != null) {
      _fillFields(_draft.mode, _draft.values);
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    _note.dispose();
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  int? get _total => parseMoney(_amount.text, _c);

  void _fillFields(SplitMode mode, Map<String, int> values) {
    for (final m in _mates) {
      final v = values[m.id];
      _fields[m.id]!.text = v == null || v == 0
          ? ''
          : mode == SplitMode.percent
          ? _percent(v)
          : formatMoney(v, _c, symbol: false);
    }
  }

  String _percent(int basis) {
    final s = (basis % 100).toString().padLeft(2, '0').replaceFirst(RegExp(r'0+$'), '');
    return '${basis ~/ 100}${s.isEmpty ? '' : '.$s'}';
  }

  /// Switching modes starts from the equal split, so there is something
  /// sensible to change rather than a column of blanks.
  void _setMode(SplitMode mode) {
    if (mode == _mode) return;
    final people = _people;
    setState(() {
      _mode = mode;
      if (people.isEmpty) return;
      if (mode == SplitMode.percent) {
        final even = divideByWeight(fullPercent, List.filled(people.length, 1));
        _fillFields(mode, {for (final (i, p) in people.indexed) p: even[i]});
      } else if (mode == SplitMode.exact) {
        final t = _total;
        _fillFields(
          mode,
          t == null || t == 0
              ? const {}
              : splitBill(
                  total: t,
                  mode: SplitMode.equal,
                  people: people,
                  turn: turnFromId(_id),
                ),
        );
      }
    });
  }

  List<String> get _people => _mode == SplitMode.equal
      ? [for (final m in _mates) if (_in.contains(m.id)) m.id]
      : [for (final m in _mates) m.id];

  Map<String, int> get _values => switch (_mode) {
    SplitMode.equal => const {},
    SplitMode.shares => {for (final m in _mates) m.id: _shareCount[m.id]!},
    SplitMode.exact => {
      for (final m in _mates)
        m.id: _fields[m.id]!.text.trim().isEmpty
            ? 0
            : parseMoney(_fields[m.id]!.text, _c) ?? -1,
    },
    SplitMode.percent => {
      // Two decimals of a percent is a whole number of basis points, so the
      // same exact reader works here.
      for (final m in _mates)
        m.id: _fields[m.id]!.text.trim().isEmpty
            ? 0
            : parseMoney(_fields[m.id]!.text.replaceAll('%', ''), Currency.usd) ?? -1,
    },
  };

  (Map<String, int>?, String?) _split() {
    final total = _total;
    if (total == null || total == 0) return (null, null);
    final values = _values;
    if (values.values.any((v) => v < 0)) {
      return (null, 'One of the numbers is not readable.');
    }
    try {
      return (
        splitBill(
          total: total,
          mode: _mode,
          people: _people,
          values: values,
          turn: turnFromId(_id),
        ),
        null,
      );
    } on SplitException catch (e) {
      final sum = values.values.fold(0, (a, b) => a + b);
      if (_mode == SplitMode.exact && sum != total) {
        final gap = formatMoney((total - sum).abs(), _c);
        return (null, sum < total ? '$gap still to share out.' : '$gap too much.');
      }
      if (_mode == SplitMode.percent && sum != fullPercent) {
        final gap = '${_percent((fullPercent - sum).abs())}%';
        return (null, sum < fullPercent ? '$gap still to share out.' : '$gap too much.');
      }
      return (null, e.message);
    }
  }

  Future<void> _save() async {
    final (shares, _) = _split();
    if (shares == null || _title.text.trim().isEmpty) {
      setState(() => _tried = true);
      return;
    }
    final photo = _draft?.photo;
    if (photo != null) await _store.clipPhoto(_id, photo);
    final bill = await _store.saveBill(
      id: _id,
      title: _title.text,
      amount: _total!,
      paidBy: _payer,
      on: _on,
      mode: _mode,
      people: _people,
      values: _values,
      note: _note.text,
      every: _every,
      ask: _ask,
      bought: _draft?.bought ?? const [],
    );
    if (mounted) Navigator.pop(context, bill);
  }

  Future<void> _pickDate() async {
    final now = _store.now;
    final d = await showDatePicker(
      context: context,
      initialDate: _on,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
      helpText: 'When was it paid?',
    );
    if (d != null) setState(() => _on = d);
  }

  @override
  Widget build(BuildContext context) {
    final (shares, problem) = _split();
    final total = _total;
    final me = _store.me;
    return PlainPage(
      title: _old == null ? 'Add a bill' : 'Edit the bill',
      onClose: () => Navigator.pop(context),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (problem != null && (total ?? 0) > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(problem, style: Type.strong.copyWith(color: oweRed, fontSize: 15)),
              ),
            ),
          PressButton(
            label: _old == null ? 'Put it on the fridge' : 'Save the changes',
            wide: true,
            onTap: _save,
          ),
        ],
      ),
      children: [
        Field(
          controller: _amount,
          semantic: 'Amount',
          hint: '0',
          autofocus: _old == null && _draft?.amount == null,
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          max: 16,
          style: Type.amount.copyWith(fontSize: 40, height: 1.1),
          onChanged: (_) => setState(() {}),
          error: !_tried
              ? null
              : _amount.text.trim().isEmpty || total == 0
              ? 'How much was it?'
              : total == null
              ? 'That is not an amount SIZ can read. Try 1240.50.'
              : null,
          help: '${_c.label}, ${_c.symbol.trim()}',
        ),
        const SizedBox(height: 16),
        Field(
          controller: _title,
          label: 'What was it for?',
          hint: 'Blinkit, electricity, momos',
          max: 40,
          onChanged: (_) => setState(() {}),
          error: _tried && _title.text.trim().isEmpty ? 'Give it a name.' : null,
        ),
        const SectionTitle('Who paid?'),
        MatePicker(
          mates: _mates,
          picked: {_payer},
          me: me,
          onTap: (id) => setState(() => _payer = id),
        ),
        const SectionTitle('How to split it'),
        Segments<SplitMode>(
          options: {for (final m in SplitMode.values) m: m.label},
          value: _mode,
          onChanged: _setMode,
        ),
        const SizedBox(height: 12),
        Sheet(
          children: [
            for (final m in _mates) _row(m, m.id == me ? 'You' : m.name, shares?[m.id]),
          ],
        ),
        if (shares != null && _mode == SplitMode.equal && shares.values.toSet().length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'It does not divide evenly, so someone covers the odd ${_c == Currency.inr ? 'paisa' : 'penny'}. SIZ shares that around from bill to bill.',
              style: Type.small,
            ),
          ),
        const SizedBox(height: 18),
        Field(
          controller: _note,
          label: 'Note in biro',
          hint: 'Kabir ate the chips',
          max: 60,
          style: Type.hand.copyWith(fontSize: 18),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: LinkButton(
            glyph: Glyph.calendar,
            label: 'Paid on ${tillDate(_on)}',
            onTap: _pickDate,
          ),
        ),
        if (_old == null) ...[
          const SectionTitle('Does it come round again?'),
          Segments<Every?>(
            options: {null: 'Just once', for (final e in Every.values) e: e.label},
            value: _every,
            onChanged: (v) => setState(() => _every = v),
          ),
          if (_every != null) ...[
            const SizedBox(height: 6),
            Press(
              onTap: () => setState(() => _ask = !_ask),
              label: 'The amount changes each time',
              toggled: _ask,
              radius: 8,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 50),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text('The amount changes each time', style: Type.strong),
                    ),
                    CheckMark(on: _ask),
                  ],
                ),
              ),
            ),
            Text(
              _ask
                  ? 'A slip goes up on the day and asks how much it was.'
                  : 'The same bill goes up by itself on the day, split the same way.',
              style: Type.small,
            ),
          ],
        ],
      ],
    );
  }

  Widget _row(Flatmate m, String name, int? share) {
    final inIt = _mode != SplitMode.equal || _in.contains(m.id);
    final amount = share == null ? '' : formatMoney(share, _c, exact: true);
    final label = Row(
      children: [
        Opacity(opacity: inIt ? 1 : .4, child: MateMagnet(m, size: 32)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Type.strong.copyWith(color: inIt ? ink : inkSoft),
          ),
        ),
      ],
    );
    Widget row(List<Widget> end) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      child: Row(children: [Expanded(child: label), const SizedBox(width: 8), ...end]),
    );
    switch (_mode) {
      case SplitMode.equal:
        return Press(
          onTap: () => setState(() => inIt ? _in.remove(m.id) : _in.add(m.id)),
          label: '$name${inIt ? ', $amount' : ', not in this one'}',
          toggled: inIt,
          radius: 4,
          child: row([
            Text(
              inIt ? amount : 'not in',
              style: inIt ? Type.amount.copyWith(fontSize: 16) : Type.small,
            ),
            const SizedBox(width: 12),
            CheckMark(on: inIt),
          ]),
        );
      case SplitMode.shares:
        final n = _shareCount[m.id]!;
        return row([
          if (amount.isNotEmpty)
            Flexible(child: Text(amount, style: Type.small, overflow: TextOverflow.ellipsis)),
          IconPress(
            glyph: Glyph.minus,
            label: 'One share less for $name',
            onTap: () => setState(() => _shareCount[m.id] = n > 0 ? n - 1 : 0),
          ),
          SizedBox(
            width: 24,
            child: Text('$n', textAlign: TextAlign.center, style: Type.amount),
          ),
          IconPress(
            glyph: Glyph.plus,
            label: 'One share more for $name',
            onTap: () => setState(() => _shareCount[m.id] = n < 99 ? n + 1 : n),
          ),
        ]);
      case SplitMode.exact:
      case SplitMode.percent:
        final percent = _mode == SplitMode.percent;
        return row([
          if (percent && amount.isNotEmpty)
            Flexible(child: Text(amount, style: Type.small, overflow: TextOverflow.ellipsis)),
          if (percent) const SizedBox(width: 10),
          SizedBox(
            width: percent ? 78 : 118,
            child: Field(
              controller: _fields[m.id]!,
              semantic: percent ? 'Percent for $name' : 'Amount for $name',
              hint: '0',
              max: 14,
              align: TextAlign.right,
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              style: Type.amount.copyWith(fontSize: 16),
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (percent)
            const Padding(
              padding: EdgeInsets.only(left: 6),
              child: Text('%', style: Type.strong),
            ),
        ]);
    }
  }
}
