import 'package:flutter/material.dart';

import '../engine/chore_rota.dart';
import '../fridge/art/chore_art.dart';
import '../fridge/art/glyphs.dart';
import '../fridge/art/vector_art.dart';
import '../models/models.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../theme/words.dart';
import '../widgets/controls.dart';
import 'page.dart';

const List<String> effortWords = [
  'A minute',
  'Quick',
  'A fair bit',
  'Hard work',
  'An afternoon',
];

class ChorePage extends StatefulWidget {
  const ChorePage({super.key, required this.store, this.chore});
  final FlatStore store;
  final Chore? chore;

  @override
  State<ChorePage> createState() => _ChorePageState();
}

class _ChorePageState extends State<ChorePage> {
  late final Chore? _old = widget.chore;
  late final _name = TextEditingController(text: _old?.name ?? '');
  late String _art = _old?.art ?? choreKinds.first.key;
  late int _points = _old?.points ?? choreKinds.first.points;
  late int _every = _old?.everyDays ?? choreKinds.first.every;
  late final Set<String> _people = {
    ...(_old?.rota ?? _store.flat.mates.map((m) => m.id)),
  };
  late DateTime _due = _old?.due ?? dayOf(_store.now);
  bool _tried = false;

  FlatStore get _store => widget.store;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _pick(ChoreKind k) => setState(() {
    final was = choreKind(_art);
    // Only fill in what the person has not already changed.
    if (_old == null) {
      if (_points == was.points) _points = k.points;
      if (_every == was.every) _every = k.every;
    }
    _art = k.key;
  });

  Future<void> _save() async {
    if (_people.isEmpty) {
      setState(() => _tried = true);
      return;
    }
    final name = _name.text.trim();
    await _store.saveChore(
      id: _old?.id,
      name: name.isEmpty ? choreKind(_art).label : name,
      art: _art,
      points: _points,
      everyDays: _every,
      people: [
        for (final m in _store.flat.mates)
          if (_people.contains(m.id)) m.id,
      ],
      due: _due,
    );
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    final chore = _old!;
    final messenger = Navigator.of(context).context;
    final undo = await _store.deleteChore(chore);
    if (!mounted) return;
    Navigator.pop(context);
    if (messenger.mounted) {
      say(messenger, '${chore.name} taken off the fridge.', action: 'Undo', onAction: undo);
    }
  }

  @override
  Widget build(BuildContext context) {
    final people = [
      for (final m in _store.flat.mates)
        if (_people.contains(m.id)) m.id,
    ];
    final turns = _store.comingTurns(
      choreId: _old?.id,
      people: people,
      points: _points,
      count: 4,
    );
    String name(String id) => id == _store.me ? 'You' : _store.flat.mate(id).name;
    return PlainPage(
      title: _old == null ? 'Add a chore' : 'Edit the chore',
      onClose: () => Navigator.pop(context),
      footer: PressButton(
        label: _old == null ? 'Put it on the fridge' : 'Save the changes',
        wide: true,
        onTap: _save,
      ),
      children: [
        SizedBox(
          height: 84,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: choreKinds.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, i) {
              final k = choreKinds[i];
              final on = k.key == _art;
              return Press(
                onTap: () => _pick(k),
                selected: on,
                label: k.label,
                radius: 16,
                child: Container(
                  width: 78,
                  decoration: BoxDecoration(
                    color: on ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: on ? ink : Colors.transparent,
                      width: 2.2,
                    ),
                  ),
                  child: Center(child: ArtIcon(k.art, size: 54)),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        Field(
          controller: _name,
          label: 'What needs doing?',
          hint: choreKind(_art).label,
          max: 28,
        ),
        const SectionTitle('How much work is it?'),
        Row(
          children: [
            for (var p = 1; p <= 5; p++)
              Expanded(
                child: Press(
                  onTap: () => setState(() => _points = p),
                  selected: p == _points,
                  label: '$p, ${effortWords[p - 1]}',
                  radius: 12,
                  child: SizedBox(
                    height: 48,
                    child: Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: p <= _points ? ink : Colors.white,
                          border: Border.all(color: ink, width: 2),
                        ),
                        child: Text(
                          '$p',
                          style: Type.heading.copyWith(
                            color: p <= _points ? Colors.white : ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '${effortWords[_points - 1]}. Worth ${plural(_points, 'point')} in the rota.',
          style: Type.small,
        ),
        const SectionTitle('How often?'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in {1, 2, 3, 7, 14, 30, 0, _every})
              Press(
                onTap: () => setState(() => _every = d),
                selected: d == _every,
                label: everyWords(d),
                radius: 22,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: d == _every ? Colors.white : Colors.white.withValues(alpha: .45),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: d == _every ? ink : const Color(0xFFB9BED2),
                      width: d == _every ? 2.2 : 1.4,
                    ),
                  ),
                  child: Text(
                    everyWords(d),
                    style: Type.strong.copyWith(fontSize: 15),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: LinkButton(
            glyph: Glyph.calendar,
            label: '${_old == null ? 'First' : 'Next'} due ${dueWords(_due, _store.now)}',
            onTap: () async {
              final now = dayOf(_store.now);
              final d = await showDatePicker(
                context: context,
                initialDate: _due,
                firstDate: _due.isBefore(now) ? _due : now,
                lastDate: addDays(now, 365),
              );
              if (d != null) setState(() => _due = dayOf(d));
            },
          ),
        ),
        const SectionTitle('Who takes turns?'),
        MatePicker(
          mates: _store.flat.mates,
          picked: _people,
          me: _store.me,
          onTap: (id) => setState(
            () => _people.contains(id) ? _people.remove(id) : _people.add(id),
          ),
        ),
        if (_people.isEmpty && _tried)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Pick at least one person.', style: Type.small.copyWith(color: oweRed)),
          ),
        if (turns.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              people.length == 1
                  ? 'Always ${name(people.first)}.'
                  : 'Going by who has done the least lately: ${turns.map(name).join(', then ')}.',
              style: Type.small.copyWith(color: ink),
            ),
          ),
        if (_old != null) ...[
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerLeft,
            child: LinkButton(
              label: 'Take it off the fridge',
              color: oweRed,
              glyph: Glyph.trash,
              onTap: _delete,
            ),
          ),
        ],
      ],
    );
  }
}
