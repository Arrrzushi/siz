import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/flat_repository.dart';
import '../engine/invite_code.dart';
import '../fridge/art/glyphs.dart';
import '../models/models.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../widgets/controls.dart';
import 'page.dart';
import 'scan_page.dart';

/// Join someone else's fridge.
class JoinPage extends StatefulWidget {
  const JoinPage({super.key, required this.store});
  final FlatStore store;

  @override
  State<JoinPage> createState() => _JoinPageState();
}

class _JoinPageState extends State<JoinPage> {
  final _code = TextEditingController();
  final _name = TextEditingController();
  String? _problem;
  bool _busy = false;
  InviteLook? _look;
  String? _seat;

  static bool get _canScan =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final code = readInviteCode(_code.text);
    if (code == null) {
      setState(() => _problem = 'Codes are 8 letters and numbers, like K7RT 4MWX.');
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final look = await widget.store.lookUpInvite(code);
      if (mounted) {
        setState(() {
          _look = look;
          _seat = look.openSeats.keys.firstOrNull;
        });
      }
    } on RepositoryException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _problem = 'Could not check that code. Check the connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scan() async {
    final text = await Navigator.of(context).push<String>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => const ScanPage()),
    );
    if (text == null || !mounted) return;
    _code.text = showInviteCode(text);
    await _find();
  }

  Future<void> _join() async {
    final look = _look!;
    final name = _seat == null ? _name.text.trim() : look.openSeats[_seat]!;
    if (name.isEmpty) {
      setState(() => _problem = 'What should the fridge call you?');
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await widget.store.join(look, seatId: _seat, name: name);
      if (mounted) Navigator.pop(context);
    } on RepositoryException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _problem = 'That did not go through. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = _look;
    return PlainPage(
      title: look == null ? 'Join a flat' : 'Join ${look.flatName}',
      onClose: () => Navigator.pop(context),
      children: look == null ? _enter() : _choose(look),
    );
  }

  List<Widget> _enter() => [
    const Text(
      'Ask someone who lives there to open the Flat page and make a code.',
      style: Type.body,
    ),
    const SizedBox(height: 18),
    Field(
      controller: _code,
      label: 'Code',
      hint: 'K7RT 4MWX',
      max: 60,
      capital: TextCapitalization.characters,
      style: Type.title.copyWith(letterSpacing: 2),
      onSubmit: (_) => _find(),
      error: _problem,
    ),
    const SizedBox(height: 16),
    PressButton(label: 'Find the fridge', wide: true, busy: _busy, onTap: _find),
    if (_canScan) ...[
      const SizedBox(height: 10),
      PressButton(
        label: 'Scan the QR',
        quiet: true,
        wide: true,
        glyph: Glyph.scan,
        onTap: _scan,
      ),
    ],
  ];

  List<Widget> _choose(InviteLook look) {
    final seats = [
      for (final (i, e) in look.openSeats.entries.indexed)
        Flatmate(id: e.key, name: e.value, tint: i),
    ];
    return [
      if (seats.isNotEmpty) ...[
        const Text('Is one of these you?', style: Type.body),
        const SizedBox(height: 12),
        MatePicker(
          mates: [...seats, const Flatmate(id: 'new', name: 'Someone new', tint: 6)],
          picked: {_seat ?? 'new'},
          me: '',
          onTap: (id) => setState(() => _seat = id == 'new' ? null : id),
        ),
        const SizedBox(height: 18),
      ],
      if (_seat == null)
        Field(
          controller: _name,
          label: 'Your name',
          max: 24,
          capital: TextCapitalization.words,
        ),
      if (_problem != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(_problem!, style: Type.small.copyWith(color: oweRed)),
        ),
      const SizedBox(height: 18),
      PressButton(label: 'Join', wide: true, busy: _busy, onTap: _join),
    ];
  }
}
