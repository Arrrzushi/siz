import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/money.dart';
import '../engine/split.dart';
import '../fridge/art/glyphs.dart';
import '../models/models.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../theme/words.dart';
import '../widgets/controls.dart';
import 'page.dart';

/// Add or edit a bill. The split is worked out live, to the last paisa.
class BillPage extends StatefulWidget {
  const BillPage({super.key, required this.store, this.bill, this.title = ''});
  final FlatStore store;
  final Bill? bill;
  final String title;

  @override
  State<BillPage> createState() => _BillPageState();
}

class _BillPageState extends State<BillPage> {
  late final Bill? _old = widget.bill;
  late final String _id = _old?.id ?? newId();
  late final _amount = TextEditingController(
    text: _old == null ? '' : formatMoney(_old.amount, _c, symbol: false),
  );
  late final _title = TextEditingController(text: _old?.title ?? widget.title);
  late final _note = TextEditingController(text: _old?.note ?? '');
  late String _payer = _old?.paidBy ?? _store.me;
  late DateTime _on = _old?.on ?? _store.now;
  late SplitMode _mode = _old?.mode ?? SplitMode.equal;
  late final Set<String> _in = {
    ...?_old?.shares.keys.where(
      (id) => _old.mode == SplitMode.equal || (_old.shares[id] ?? 0) > 0,
    ),
    if (_old == null) ..._mates.map((m) => m.id),
  };
  late final Map<String, TextEditingController> _fields = {
    for (final m in _mates) m.id: TextEditingController(),
  };
  late final Map<String, int> _shareCount = {
    for (final m in _mates)
      m.id: _old?.mode == SplitMode.shares ? _old!.values[m.id] ?? 0 : 1,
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
    if (_old != null) _fillFields(_old.mode, _old.values);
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
          autofocus: _old == null && widget.title.isEmpty,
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

class CheckMark extends StatelessWidget {
  const CheckMark({super.key, required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    decoration: BoxDecoration(
      color: on ? ink : Colors.white,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: on ? ink : const Color(0xFF8A90B5), width: 2),
    ),
    child: on
        ? const Center(child: GlyphIcon(Glyph.check, size: 18, color: Colors.white))
        : null,
  );
}
