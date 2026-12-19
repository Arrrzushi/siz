import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/device_box.dart';
import '../fridge/art/glyphs.dart';
import '../fridge/darkroom.dart';
import '../fridge/pinned.dart';
import '../models/models.dart';
import '../platform/haptics.dart';
import '../platform/sounds.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../widgets/controls.dart';

Future<T?> _liftOff<T>(BuildContext context, Widget child) => Navigator.of(context).push(
  PageRouteBuilder<T>(
    opaque: false,
    barrierDismissible: true,
    barrierLabel: 'Back to the fridge',
    barrierColor: const Color(0x991F2766),
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (context, a, b) => Scaffold(
      backgroundColor: Colors.transparent,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.pop(context),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: GestureDetector(onTap: () {}, child: child),
            ),
          ),
        ),
      ),
    ),
    transitionsBuilder: (context, a, b, child) => FadeTransition(
      opacity: CurvedAnimation(parent: a, curve: const Interval(0, .6)),
      child: MediaQuery.disableAnimationsOf(context)
          ? child
          : ScaleTransition(
              scale: Tween(
                begin: .8,
                end: 1.0,
              ).animate(CurvedAnimation(parent: a, curve: const Cubic(.2, 1.1, .3, 1))),
              child: child,
            ),
    ),
  ),
);

/// Write a sticky note, or read one off the door.
Future<void> writeNote(BuildContext context, FlatStore store, [Pin? note]) =>
    _liftOff(context, _NoteEditor(store: store, note: note, page: context));

class _NoteEditor extends StatefulWidget {
  const _NoteEditor({required this.store, required this.note, required this.page});
  final FlatStore store;
  final Pin? note;
  final BuildContext page;

  @override
  State<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<_NoteEditor> {
  late final _text = TextEditingController(text: widget.note?.text ?? '');
  late int _tint = widget.note?.tint ?? widget.store.data.pins.length % notePapers.length;
  late String? _to = widget.note?.to;

  FlatStore get _store => widget.store;

  /// People do not rewrite each other's notes.
  bool get _mine => widget.note == null || widget.note!.by == _store.me;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final t = _text.text.trim();
    if (t.isEmpty) return Navigator.pop(context);
    final old = widget.note;
    Haptics.light();
    Sounds.play(Sound.paper);
    Navigator.pop(context);
    await _store.savePins([
      if (old == null)
        _store.newPin(PinKind.note, text: t, tint: _tint, to: _to)
      else
        old.copyWith(text: t, tint: _tint, to: _to, toEveryone: _to == null),
    ]);
  }

  Future<void> _takeDown() async {
    final page = widget.page;
    Navigator.pop(context);
    final undo = await _store.removePin(widget.note!);
    if (page.mounted) {
      say(page, 'Note taken down.', action: 'Undo', onAction: () => unawaited(undo()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final (_, face, glue) = notePapers[_tint];
    final side = math.min(300.0, MediaQuery.sizeOf(context).width - 56);
    final by = widget.note?.by ?? _store.me;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.rotate(
            angle: -.018,
            child: Container(
              width: side,
              constraints: BoxConstraints(minHeight: side * .96),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [glue, face, Color.lerp(face, Colors.white, .4)!],
                  stops: const [0, .2, 1],
                ),
                boxShadow: const [
                  BoxShadow(color: Color(0x40101440), blurRadius: 3, offset: Offset(1, 2)),
                  BoxShadow(color: Color(0x40101440), blurRadius: 22, offset: Offset(4, 14)),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(20, 22, 18, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_to != null)
                    Text(
                      '${_to == _store.me ? 'You' : _store.flat.mate(_to!).name},',
                      style: Type.hand.copyWith(fontSize: 22),
                    ),
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: side * .52),
                    child: _mine
                        ? Semantics(
                            label: 'The note',
                            textField: true,
                            child: TextField(
                              controller: _text,
                              autofocus: widget.note == null,
                              maxLines: null,
                              textCapitalization: TextCapitalization.sentences,
                              autofillHints: null,
                              inputFormatters: [LengthLimitingTextInputFormatter(120)],
                              style: Type.hand.copyWith(fontSize: 27, height: 1.25),
                              cursorColor: biro,
                              decoration: InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(vertical: 4),
                                hintText: 'Gone for milk',
                                hintStyle: Type.hand.copyWith(
                                  fontSize: 27,
                                  height: 1.25,
                                  color: const Color(0xFF596091),
                                ),
                              ),
                            ),
                          )
                        : Text(
                            widget.note!.text,
                            style: Type.hand.copyWith(fontSize: 27, height: 1.25),
                          ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      by == _store.me && _store.flat.mates.length < 2
                          ? ''
                          : _store.flat.mate(by).name,
                      style: Type.hand.copyWith(fontSize: 19, color: const Color(0xFF3B4380)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_mine) ...[
                  if (_store.flat.mates.length > 1) ...[
                    Text('Who is it for?', style: Type.strong.copyWith(fontSize: 15)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      children: [
                        _Choice(
                          label: 'Everyone',
                          on: _to == null,
                          onTap: () => setState(() => _to = null),
                        ),
                        for (final m in _store.flat.mates)
                          if (m.id != _store.me)
                            _Choice(
                              label: m.name,
                              on: _to == m.id,
                              onTap: () => setState(() => _to = m.id),
                            ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      for (final (i, (name, face, glue)) in notePapers.indexed)
                        Press(
                          onTap: () => setState(() => _tint = i),
                          selected: i == _tint,
                          label: '$name paper',
                          radius: 8,
                          child: SizedBox(
                            width: 48,
                            height: 46,
                            child: Center(
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: face,
                                  border: Border.all(
                                    color: i == _tint ? ink : glue,
                                    width: i == _tint ? 2.8 : 1.4,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ValueListenableBuilder(
                    valueListenable: _text,
                    builder: (context, v, _) => PressButton(
                      label: widget.note == null ? 'Stick it on the door' : 'Save the note',
                      wide: true,
                      onTap: v.text.trim().isEmpty ? null : _save,
                    ),
                  ),
                ],
                if (widget.note != null)
                  Padding(
                    padding: EdgeInsets.only(top: _mine ? 10 : 0),
                    child: PressButton(
                      label: 'Take it down',
                      quiet: true,
                      wide: true,
                      onTap: _takeDown,
                    ),
                  ),
                if (!_mine) ...[
                  const SizedBox(height: 10),
                  PressButton(label: 'Done', wide: true, onTap: () => Navigator.pop(context)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.on, required this.onTap});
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
          constraints: const BoxConstraints(maxWidth: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: on ? ink : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: on ? ink : const Color(0xFF8A90B5), width: 1.5),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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

/// Takes a print off the door to look at it properly.
Future<void> lookAtPhoto(BuildContext context, FlatStore store, Photo photo) =>
    _liftOff(context, _PhotoView(store: store, photo: photo, page: context));

class _PhotoView extends StatefulWidget {
  const _PhotoView({required this.store, required this.photo, required this.page});
  final FlatStore store;
  final Photo photo;
  final BuildContext page;

  @override
  State<_PhotoView> createState() => _PhotoViewState();
}

class _PhotoViewState extends State<_PhotoView> {
  late final _caption = TextEditingController(text: widget.photo.caption);

  bool get _isReceipt => widget.photo.bill != null;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  /// Writing gets smaller to fit under the photo, as it would with a pen.
  static double _penSize(String text, double room, double most) {
    if (text.isEmpty) return most;
    final line = TextPainter(
      text: TextSpan(
        text: text,
        style: Type.hand.copyWith(fontSize: most),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final wide = line.width;
    line.dispose();
    return wide <= room ? most : math.max(14, most * room / wide);
  }

  Future<void> _done() async {
    Navigator.pop(context);
    if (!_isReceipt && _caption.text.trim() != widget.photo.caption) {
      await widget.store.device.caption(widget.photo.id, _caption.text.trim());
    }
  }

  Future<void> _takeDown() async {
    final page = widget.page;
    Navigator.pop(context);
    final undo = await widget.store.device.remove(widget.photo.id);
    if (page.mounted) {
      say(
        page,
        _isReceipt ? 'Photo removed.' : 'Photo taken down.',
        action: 'Undo',
        onAction: () => unawaited(undo()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = MediaQuery.sizeOf(context);
    final p = widget.photo;
    final small = printSize(p.width, p.height);
    final k = math.min(
      math.min(460, room.width - 56) / small.width,
      math.max(240, room.height - 330) / small.height,
    );
    final size = small * k;
    final strip = size.width / 148 * 27;
    final darkroom = Darkroom.of(widget.store.device);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.rotate(
            angle: .012,
            child: Container(
              width: size.width,
              height: size.height,
              decoration: const BoxDecoration(
                boxShadow: [
                  BoxShadow(color: Color(0x40101440), blurRadius: 4, offset: Offset(1, 2)),
                  BoxShadow(color: Color(0x4D101440), blurRadius: 26, offset: Offset(5, 16)),
                ],
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ListenableBuilder(
                      listenable: darkroom,
                      builder: (context, _) => CustomPaint(
                        painter: _PrintPainter(darkroom[p]),
                        child: Semantics(
                          image: true,
                          label: p.caption.isEmpty ? 'Photo' : 'Photo, ${p.caption}',
                        ),
                      ),
                    ),
                  ),
                  if (!_isReceipt)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 0,
                      height: math.max(44, strip),
                      child: Center(
                        child: Semantics(
                          label: 'Write under the photo',
                          textField: true,
                          child: ValueListenableBuilder(
                            valueListenable: _caption,
                            builder: (context, v, _) => TextField(
                              controller: _caption,
                              textAlign: TextAlign.center,
                              autofillHints: null,
                              inputFormatters: [LengthLimitingTextInputFormatter(28)],
                              onSubmitted: (_) => _done(),
                              textAlignVertical: TextAlignVertical.center,
                              style: Type.hand.copyWith(
                                fontSize: _penSize(
                                  v.text,
                                  size.width - 34,
                                  14.5 * size.width / 148,
                                ),
                                height: 1.1,
                              ),
                              cursorColor: biro,
                              decoration: InputDecoration(
                                isCollapsed: true,
                                border: InputBorder.none,
                                hintText: 'Write something here',
                                hintStyle: Type.hand.copyWith(
                                  fontSize: 13 * size.width / 148,
                                  height: 1.1,
                                  color: const Color(0xFF6E749A),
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
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const GlyphIcon(Glyph.phone, size: 18, color: inkSoft),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        p.drawn
                            ? 'A drawing, hung up for the sample flat.'
                            : 'This photo is kept on this device and nowhere else.',
                        style: Type.small,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: PressButton(
                        label: _isReceipt ? 'Remove it' : 'Take it down',
                        quiet: true,
                        wide: true,
                        onTap: _takeDown,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PressButton(label: 'Done', wide: true, onTap: _done),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PrintPainter extends CustomPainter {
  const _PrintPainter(this.image);
  final ui.Image? image;

  @override
  void paint(Canvas canvas, Size size) => paintPrint(canvas, size, image, '');

  @override
  bool shouldRepaint(_PrintPainter old) => old.image != image;
}
