import 'dart:async';

import 'package:flutter/material.dart';

import '../data/device_box.dart';
import '../fridge/art/glyphs.dart';
import '../fridge/art/sticker_art.dart';
import '../fridge/door_paint.dart';
import '../fridge/magnets.dart';
import '../fridge/paper.dart';
import '../fridge/pinned.dart';
import '../models/models.dart';
import '../platform/haptics.dart';
import '../platform/photos.dart';
import '../platform/sounds.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../widgets/controls.dart';
import 'note_editor.dart';

const doorFullWords = 'That is as much as one door can hold. Peel something off first.';

/// Something in the hand on its way from the tin to the door.
class DressItem {
  const DressItem(this.kind, {this.art = '', this.text = '', this.tint = 0});
  final PinKind kind;
  final String art;
  final String text;
  final int tint;
}

enum DressPart {
  paint('Paint'),
  stickers('Stickers'),
  letters('Letters'),
  paper('Notes, photos');

  const DressPart(this.label);
  final String label;
}

/// Everything in the magnet tin, one part at a time. On a phone each part is
/// a strip to slide along, so dragging upwards lifts a piece out onto the
/// door. On a laptop it is a sheet of them.
class DressPicker extends StatelessWidget {
  const DressPicker({
    super.key,
    required this.store,
    required this.part,
    required this.strip,
  });
  final FlatStore store;
  final DressPart part;
  final bool strip;

  Future<void> _put(BuildContext context, DressItem d) async {
    if (store.doorIsFull) return say(context, doorFullWords);
    Haptics.tick();
    Sounds.play(Sound.paper);
    final pin = store.newPin(d.kind, text: d.text, art: d.art, tint: d.tint);
    await store.savePins([pin]);
  }

  @override
  Widget build(BuildContext context) => switch (part) {
    DressPart.paint => _Paint(store: store, strip: strip),
    DressPart.stickers => _lay(
      rows: 2,
      children: [
        for (final s in stickers)
          _Piece(
            item: DressItem(PinKind.sticker, art: s.key),
            label: '${s.label} sticker',
            size: s.size * (strip ? .84 : 1),
            painter: StickerPainter(s),
            onTap: () => _put(context, DressItem(PinKind.sticker, art: s.key)),
          ),
      ],
    ),
    DressPart.letters => _lay(
      rows: 2,
      children: [
        for (final (i, ch) in _letters.split('').indexed)
          Builder(
            builder: (context) {
              // A used letter comes back in the next colour along.
              final used = store.data.pins
                  .where((p) => p.kind == PinKind.letter && p.text == ch)
                  .length;
              final tint = (i * 3 + used) % plastics.length;
              final item = DressItem(PinKind.letter, text: ch, tint: tint);
              return _Piece(
                item: item,
                label: 'Letter $ch',
                size: LetterMagnet(ch, plasticOf(tint), 40).size,
                painter: LetterPainter(ch, tint),
                onTap: () => _put(context, item),
              );
            },
          ),
      ],
    ),
    DressPart.paper => _Papers(store: store, strip: strip),
  };

  static const _letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!?&+';

  Widget _lay({required int rows, required List<Widget> children}) => strip
      ? SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var r = 0; r < rows; r++)
                Padding(
                  padding: EdgeInsets.only(top: r == 0 ? 0 : 8),
                  child: Row(
                    children: [
                      for (var i = r; i < children.length; i += rows) children[i],
                    ],
                  ),
                ),
            ],
          ),
        )
      : Wrap(
          spacing: 6,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: children,
        );
}

/// Tap to put it up, or drag it to where it should go.
class _Piece extends StatelessWidget {
  const _Piece({
    required this.item,
    required this.label,
    required this.size,
    required this.painter,
    required this.onTap,
  });
  final DressItem item;
  final String label;
  final Size size;
  final CustomPainter painter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = SizedBox(
      width: size.width < 44 ? 44 : size.width,
      height: size.height < 44 ? 48 : size.height,
      child: Center(child: CustomPaint(size: size, painter: painter)),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Draggable<DressItem>(
        data: item,
        affinity: Axis.vertical,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        onDragStarted: () {
          Haptics.tick();
          Sounds.play(Sound.paper);
        },
        feedback: Transform.translate(
          offset: Offset(-size.width * .58, -size.height * .58),
          child: Transform.rotate(
            angle: -.06,
            child: CustomPaint(size: size * 1.16, painter: painter),
          ),
        ),
        childWhenDragging: Opacity(opacity: .25, child: look),
        child: Press(
          onTap: onTap,
          label: label,
          hint: 'Put it on the door',
          radius: 10,
          builder: (context, down, child) => AnimatedScale(
            scale: down ? .93 : 1,
            duration: const Duration(milliseconds: 110),
            child: child,
          ),
          child: MouseRegion(cursor: SystemMouseCursors.grab, child: look),
        ),
      ),
    );
  }
}

class StickerPainter extends CustomPainter {
  const StickerPainter(this.sticker);
  final Sticker sticker;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / sticker.size.width);
    sticker
      ..paintCutLine(canvas)
      ..paint(canvas);
  }

  @override
  bool shouldRepaint(StickerPainter old) => old.sticker != sticker;
}

class LetterPainter extends CustomPainter {
  const LetterPainter(this.letter, this.tint);
  final String letter;
  final int tint;
  static final Map<String, Baked> _made = {};

  @override
  void paint(Canvas canvas, Size size) {
    final b = _made['$letter$tint'] ??= LetterMagnet(letter, plasticOf(tint), 40).bake(2.6);
    canvas.scale(size.width / b.size.width);
    b.paintFlat(canvas);
  }

  @override
  bool shouldRepaint(LetterPainter old) => old.letter != letter || old.tint != tint;
}

class _Paint extends StatelessWidget {
  const _Paint({required this.store, required this.strip});
  final FlatStore store;
  final bool strip;

  @override
  Widget build(BuildContext context) {
    final enamel = Enamel.of(store.flat.enamel);
    final finish = Finish.of(store.flat.finish);
    final doors = [
      for (final e in Enamel.values)
        _Door(
          enamel: e,
          finish: finish,
          on: e == enamel,
          label: e.label,
          onTap: () => unawaited(store.editFlat(enamel: e.name)),
        ),
    ];
    final finishes = [
      for (final f in Finish.values)
        _Door(
          enamel: enamel,
          finish: f,
          on: f == finish,
          label: f.label,
          onTap: () => unawaited(store.editFlat(finish: f.name)),
        ),
    ];
    if (strip) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        child: Row(
          children: [
            ...doors,
            Container(
              width: 2,
              height: 96,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              color: ink.withValues(alpha: .18),
            ),
            ...finishes,
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 4, runSpacing: 10, children: doors),
        const SizedBox(height: 18),
        const Text('Finish', style: Type.strong),
        const SizedBox(height: 8),
        Wrap(spacing: 4, runSpacing: 10, children: finishes),
      ],
    );
  }
}

class _Door extends StatelessWidget {
  const _Door({
    required this.enamel,
    required this.finish,
    required this.on,
    required this.label,
    required this.onTap,
  });
  final Enamel enamel;
  final Finish finish;
  final bool on;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    selected: on,
    label: label,
    radius: 14,
    child: SizedBox(
      width: 82,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 66,
            height: 86,
            padding: const EdgeInsets.all(3.4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: on ? ink : Colors.transparent, width: 2.6),
            ),
            child: CustomPaint(painter: MiniDoorPainter(enamel, finish)),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: Type.small.copyWith(
                color: ink,
                fontWeight: on ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class MiniDoorPainter extends CustomPainter {
  const MiniDoorPainter(this.enamel, this.finish);
  final Enamel enamel;
  final Finish finish;

  @override
  void paint(Canvas canvas, Size size) {
    final big = Size(232, 232 * size.height / size.width);
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)),
    );
    canvas.scale(size.width / big.width);
    DoorPainter(enamel, finish: finish).paint(canvas, big);
  }

  @override
  bool shouldRepaint(MiniDoorPainter old) =>
      old.enamel != enamel || old.finish != finish;
}

class _Papers extends StatelessWidget {
  const _Papers({required this.store, required this.strip});
  final FlatStore store;
  final bool strip;

  Future<void> _photo(BuildContext context, {required bool camera}) =>
      pinUpPhoto(context, store, camera: camera);

  @override
  Widget build(BuildContext context) {
    final pieces = [
      _Offer(
        label: 'Write a note',
        onTap: () => unawaited(writeNote(context, store)),
        size: stickySize * .84,
        painter: const _NoteSample(),
      ),
      _Offer(
        label: 'Pin up a photo',
        onTap: () => unawaited(_photo(context, camera: false)),
        size: const Size(88, 92),
        painter: const _PrintSample(Glyph.photo),
      ),
      if (hasCamera)
        _Offer(
          label: 'Take a photo',
          onTap: () => unawaited(_photo(context, camera: true)),
          size: const Size(88, 92),
          painter: const _PrintSample(Glyph.camera),
        ),
    ];
    final words = Text(
      store.isShared
          ? 'Notes reach everyone in the flat. Photos stay on this device.'
          : 'Photos stay on this device.',
      style: Type.small,
    );
    if (strip) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
        child: Row(
          children: [
            ...pieces,
            const SizedBox(width: 10),
            SizedBox(width: 150, child: words),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Wrap(spacing: 8, children: pieces), const SizedBox(height: 10), words],
    );
  }
}

/// Picks a picture and hangs it on the door.
Future<void> pinUpPhoto(BuildContext context, FlatStore store, {bool camera = false}) async {
  try {
    final p = await pickPhoto(camera: camera);
    if (p == null) return;
    await store.device.add(
      Photo(id: newId(), flat: store.flat.id, width: p.width, height: p.height),
      p.bytes,
    );
    if (context.mounted) say(context, 'It is up. Tap it to write underneath.');
  } on PhotoProblem catch (e) {
    if (context.mounted) say(context, e.message);
  } catch (_) {
    if (context.mounted) say(context, 'There was no room on this device to keep that photo.');
  }
}

class _Offer extends StatelessWidget {
  const _Offer({
    required this.label,
    required this.onTap,
    required this.size,
    required this.painter,
  });
  final String label;
  final VoidCallback onTap;
  final Size size;
  final CustomPainter painter;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    label: label,
    radius: 10,
    builder: (context, down, child) => AnimatedScale(
      scale: down ? .95 : 1,
      duration: const Duration(milliseconds: 110),
      child: child,
    ),
    child: SizedBox(
      width: 124,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 100,
            child: Center(child: CustomPaint(size: size, painter: painter)),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, maxLines: 1, style: Type.strong.copyWith(fontSize: 14.5)),
          ),
        ],
      ),
    ),
  );
}

class _NoteSample extends CustomPainter {
  const _NoteSample();

  @override
  void paint(Canvas canvas, Size size) {
    void sheet(int paperTint, double turn, Offset by) {
      canvas.save();
      canvas.translate(size.width / 2 + by.dx, size.height / 2 + by.dy);
      canvas.rotate(turn);
      final r = Rect.fromCenter(center: Offset.zero, width: size.width * .82, height: size.height * .84);
      canvas.drawRect(
        r.translate(1.5, 3),
        Paint()
          ..color = const Color(0x40161A3C)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4),
      );
      canvas.drawRect(r, Paint()..color = notePapers[paperTint].$2);
      canvas.drawRect(
        Rect.fromLTWH(r.left, r.top, r.width, 11),
        Paint()..color = notePapers[paperTint].$3,
      );
      canvas.restore();
    }

    sheet(2, .16, const Offset(5, 3));
    sheet(1, .05, const Offset(2, 1));
    sheet(0, -.06, Offset.zero);
    final t = layText('gone for\nmilk', Type.hand.copyWith(fontSize: 17, height: 1.1), lines: 2);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2 + 4);
    canvas.rotate(-.06);
    t.paint(canvas, Offset(-t.width / 2, -t.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NoteSample old) => false;
}

class _PrintSample extends CustomPainter {
  const _PrintSample(this.glyph);
  final Glyph glyph;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(.04);
    final r = Rect.fromCenter(center: Offset.zero, width: size.width * .92, height: size.height * .94);
    canvas.drawRect(
      r.translate(1.5, 3),
      Paint()
        ..color = const Color(0x40161A3C)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4),
    );
    canvas.drawRect(r, Paint()..color = Colors.white);
    final hole = Rect.fromLTRB(r.left + 5, r.top + 5, r.right - 5, r.bottom - 17);
    canvas.drawRect(hole, Paint()..color = const Color(0xFFCBDDF0));
    canvas.translate(hole.center.dx - 16, hole.center.dy - 16);
    paintGlyph(canvas, glyph, 32, ink);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PrintSample old) => old.glyph != glyph;
}
