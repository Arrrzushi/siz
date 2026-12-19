import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/flat_repository.dart';
import '../engine/invite_code.dart';
import '../engine/money.dart';
import '../engine/upi.dart';
import '../fridge/art/glyphs.dart';
import '../kitchen/wall.dart';
import '../models/models.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../widgets/controls.dart';
import '../widgets/qr_view.dart';
import 'page.dart';

/// People, invites, and how the fridge looks.
class FlatTab extends StatefulWidget {
  const FlatTab({super.key, required this.store, required this.onLeft, this.onDress});
  final FlatStore store;
  final VoidCallback onLeft;

  /// Opens the magnet tin, when it is not already on the screen.
  final VoidCallback? onDress;

  @override
  State<FlatTab> createState() => _FlatTabState();
}

class _FlatTabState extends State<FlatTab> {
  late final _name = TextEditingController(text: _store.flat.name);
  final _newMate = TextEditingController();
  String? _code;
  String? _codeProblem;
  bool _busy = false;

  FlatStore get _store => widget.store;

  @override
  void dispose() {
    _name.dispose();
    _newMate.dispose();
    super.dispose();
  }

  Future<void> _invite() async {
    setState(() => _busy = true);
    try {
      final code = await _store.createInvite();
      if (mounted) setState(() => _code = code);
    } on RepositoryException catch (e) {
      if (mounted) setState(() => _codeProblem = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _codeProblem = 'No code this time. Check the connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _store,
    builder: (context, _) {
      if (!_store.hasFlat) return const SizedBox();
      final flat = _store.flat;
      final mates = flat.mates;
      return PaperColumn(
        title: 'The flat',
        children: [
          Field(
            controller: _name,
            label: 'Name on the fridge',
            max: 14,
            capital: TextCapitalization.words,
            onSubmit: (_) => _rename(),
          ),
          ValueListenableBuilder(
            valueListenable: _name,
            builder: (context, v, _) {
              final t = v.text.trim();
              if (t.isEmpty || t == flat.name) return const SizedBox(height: 4);
              return Align(
                alignment: Alignment.centerLeft,
                child: LinkButton(label: 'Change the letters to $t', onTap: _rename),
              );
            },
          ),
          if (widget.onDress != null) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: PressButton(
                label: 'Dress the door',
                glyph: Glyph.sticker,
                compact: true,
                quiet: true,
                onTap: widget.onDress,
              ),
            ),
          ],
          const SectionTitle('Who lives here'),
          Sheet(
            children: [
              for (final m in mates) _mateRow(m, mates.length),
            ],
          ),
          const SizedBox(height: 10),
          if (mates.length < maxFlatmates)
            Row(
              children: [
                Expanded(
                  child: Field(
                    controller: _newMate,
                    semantic: 'Name of a new flatmate',
                    hint: 'Add a flatmate',
                    max: 24,
                    capital: TextCapitalization.words,
                    onSubmit: (_) => _addMate(),
                  ),
                ),
                const SizedBox(width: 8),
                PressButton(label: 'Add', compact: true, onTap: _addMate),
              ],
            )
          else
            const Text(
              'Eight is the most one fridge can hold.',
              style: Type.small,
            ),
          if (!_store.isShared)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'You are looking at this as ${_store.myself.name}. Tap someone to see it as they would.',
                style: Type.small,
              ),
            ),
          const SectionTitle('Invite by code'),
          _inviteBox(),
          const SectionTitle('Sounds'),
          Sheet(
            children: [
              Press(
                onTap: () => _store.device.quiet = !_store.device.quiet,
                label: 'Magnets clack and paper tears out loud',
                toggled: !_store.device.quiet,
                radius: 4,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 11, 4, 11),
                  child: Row(
                    children: [
                      const GlyphIcon(Glyph.sound),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Magnets clack, paper tears', style: Type.strong),
                            Text('Only on this device', style: Type.small),
                          ],
                        ),
                      ),
                      CheckMark(on: !_store.device.quiet),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SectionTitle('Currency'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in Currency.values)
                Press(
                  onTap: () => _currency(c),
                  selected: c == flat.currency,
                  label: c.label,
                  radius: 22,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44, minWidth: 64),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: c == flat.currency ? Colors.white : Colors.white.withValues(alpha: .45),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: c == flat.currency ? ink : const Color(0xFFB9BED2),
                        width: c == flat.currency ? 2.2 : 1.4,
                      ),
                    ),
                    child: Text(
                      c.symbol.trim() == c.code ? c.code : '${c.symbol} ${c.code}',
                      textAlign: TextAlign.center,
                      style: Type.strong.copyWith(fontSize: 15),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 22,
            children: [
              LinkButton(
                label: 'Tidy the door',
                onTap: () async {
                  await _store.tidyDoor();
                  if (context.mounted) say(context, 'Everything is back in its place.');
                },
              ),
              if (_store.isSample)
                LinkButton(label: 'Put the sample flat away', onTap: widget.onLeft)
              else
                LinkButton(
                  label: _store.isShared ? 'Leave this flat' : 'Empty this fridge',
                  color: oweRed,
                  onTap: _leave,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _store.isShared
                ? 'This flat is shared. Changes reach everyone in it.'
                : 'This flat is kept on this device and nowhere else.',
            style: Type.small,
          ),
        ],
      );
    },
  );

  void _rename() {
    final t = _name.text.trim();
    if (t.isEmpty) return;
    FocusScope.of(context).unfocus();
    unawaited(_store.editFlat(name: t));
  }

  void _addMate() {
    final t = _newMate.text.trim();
    if (t.isEmpty) return;
    unawaited(_store.addMate(t));
    _newMate.clear();
  }

  Future<void> _currency(Currency c) async {
    final from = _store.currency;
    if (c == from) return;
    if (_store.data.bills.isNotEmpty) {
      if (c.decimals != from.decimals) {
        say(
          context,
          'The bills are in ${from.label.toLowerCase()}s, which do not carry over to ${c.code}. Clear them first.',
        );
        return;
      }
      final ok = await confirm(
        context,
        title: 'Switch to ${c.code}?',
        body: 'The numbers on every bill stay the same. Only the currency sign changes; nothing is converted.',
        yes: 'Switch',
      );
      if (!ok) return;
    }
    await _store.editFlat(currency: c);
  }

  Widget _mateRow(Flatmate m, int count) {
    final me = m.id == _store.me;
    final balance = _store.data.balances[m.id] ?? 0;
    return Row(
      children: [
        Expanded(
          child: Press(
            onTap: _store.isShared || me ? () => _editMate(m) : () => _become(m),
            hint: _store.isShared || me ? 'Edit' : 'See the fridge as ${m.name}',
            radius: 4,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
              child: Row(
                children: [
                  MateMagnet(m, size: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(me ? '${m.name} (you)' : m.name, style: Type.strong),
                        Text(
                          m.upi.isEmpty ? 'No UPI ID yet' : m.upi,
                          overflow: TextOverflow.ellipsis,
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
        if (!me && count > 1 && balance == 0)
          IconPress(
            glyph: Glyph.trash,
            label: '${m.name} has moved out',
            color: inkSoft,
            onTap: () => _remove(m),
          ),
        IconPress(
          glyph: Glyph.pencil,
          label: 'Edit ${m.name}',
          onTap: () => _editMate(m),
        ),
      ],
    );
  }

  Future<void> _become(Flatmate m) async {
    await _store.switchMe(m.id);
    if (mounted) say(context, 'Now looking as ${m.name}.');
  }

  Future<void> _remove(Flatmate m) async {
    final yes = await confirm(
      context,
      title: '${m.name} has moved out?',
      body: 'They come off new bills and the chore rota. Old bills still show their name.',
      yes: 'Moved out',
    );
    if (yes) await _store.removeMate(m);
  }

  Future<void> _editMate(Flatmate m) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    barrierColor: const Color(0x8C1F2766),
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (context) => _MateEditor(store: _store, mate: m),
  );

  Widget _inviteBox() {
    final body = <Widget>[];
    if (!_store.isShared) {
      body.add(
        Text(
          _store.isSample
              ? 'This is a sample flat, so there is nobody to invite.'
              : 'Not available in this copy. Your flat lives on this device only, so there is nothing for another phone to join. A build connected to Firebase gives you a code and a QR here. Until then, add flatmates by name above.',
          style: Type.body.copyWith(fontSize: 15),
        ),
      );
    } else if (_code == null) {
      body.addAll([
        const Text(
          'A code lets someone join this fridge from their own phone. It stops working after 3 days.',
          style: Type.body,
        ),
        const SizedBox(height: 12),
        if (_codeProblem != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(_codeProblem!, style: Type.small.copyWith(color: oweRed)),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: PressButton(label: 'Make a code', busy: _busy, onTap: _invite),
        ),
      ]);
    } else {
      body.addAll([
        Center(
          child: QrView(
            inviteQrText(_code!),
            size: 210,
            label: 'QR code for ${showInviteCode(_code!)}',
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: SelectableText(
            showInviteCode(_code!),
            style: Type.title.copyWith(fontSize: 32, letterSpacing: 2),
          ),
        ),
        Center(
          child: LinkButton(
            glyph: Glyph.copy,
            label: 'Copy the code',
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: _code!));
              if (mounted) say(context, 'Code copied.');
            },
          ),
        ),
        const Text(
          'In SIZ, they choose "Join with a code" and scan or type this. It stops working after 3 days.',
          textAlign: TextAlign.center,
          style: Type.small,
        ),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body);
  }

  Future<void> _leave() async {
    final shared = _store.isShared;
    final yes = await confirm(
      context,
      title: shared ? 'Leave ${_store.flat.name}?' : 'Empty this fridge?',
      body: shared
          ? 'It stays there for everyone else. You will need a new code to come back.'
          : 'Every bill, chore and shopping item on this device is deleted. There is no undo.',
      yes: shared ? 'Leave' : 'Empty it',
    );
    if (!yes) return;
    await _store.leave();
    widget.onLeft();
  }
}

class _MateEditor extends StatefulWidget {
  const _MateEditor({required this.store, required this.mate});
  final FlatStore store;
  final Flatmate mate;

  @override
  State<_MateEditor> createState() => _MateEditorState();
}

class _MateEditorState extends State<_MateEditor> {
  late final _name = TextEditingController(text: widget.mate.name);
  late final _upi = TextEditingController(text: widget.mate.upi);
  late int _tint = widget.mate.tint;
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    _upi.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final upi = _upi.text.trim();
    if (_name.text.trim().isEmpty) return;
    if (upi.isNotEmpty && !isUpiId(upi)) {
      setState(() => _problem = 'A UPI ID looks like name@bank.');
      return;
    }
    await widget.store.saveMate(
      widget.mate.copyWith(name: _name.text.trim(), upi: upi, tint: _tint),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(18, 20, 18, 18 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Field(
            controller: _name,
            label: 'Name',
            max: 24,
            capital: TextCapitalization.words,
          ),
          const SizedBox(height: 14),
          Field(
            controller: _upi,
            label: 'UPI ID',
            hint: 'name@bank',
            capital: TextCapitalization.none,
            keyboard: TextInputType.emailAddress,
            error: _problem,
            help: 'Lets flatmates open their bank app with the amount filled in.',
          ),
          const SizedBox(height: 14),
          Text('Magnet', style: Type.strong.copyWith(fontSize: 15)),
          const SizedBox(height: 4),
          Wrap(
            children: [
              for (var i = 0; i < plastics.length; i++)
                Press(
                  onTap: () => setState(() => _tint = i),
                  selected: i == _tint,
                  label: 'Magnet colour ${i + 1}',
                  radius: 24,
                  child: Container(
                    width: 48,
                    height: 50,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: i == _tint ? ink : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                    child: MateMagnet(widget.mate.copyWith(tint: i), size: 34),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          PressButton(label: 'Save', wide: true, onTap: _save),
        ],
      ),
    ),
  );
}
