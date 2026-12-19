import 'package:flutter/material.dart';

import '../door/dress.dart';
import '../fridge/magnets.dart';
import '../kitchen/wall.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../widgets/controls.dart';
import 'page.dart';

/// On a laptop: one long sheet of everything that can go on the door.
class DressTab extends StatelessWidget {
  const DressTab({super.key, required this.store});
  final FlatStore store;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) => !store.hasFlat
        ? const SizedBox()
        : PaperColumn(
            title: 'Dress the door',
            children: [
              const Text(
                'Drag things across to the fridge, or click one and it finds its own place.',
                style: Type.body,
              ),
              const SectionTitle('Notes and photos'),
              DressPicker(store: store, part: DressPart.paper, strip: false),
              const SectionTitle('Stickers'),
              DressPicker(store: store, part: DressPart.stickers, strip: false),
              const SectionTitle('Letters'),
              DressPicker(store: store, part: DressPart.letters, strip: false),
              const SectionTitle('Paint'),
              DressPicker(store: store, part: DressPart.paint, strip: false),
            ],
          ),
  );
}

/// On a phone: the tin the magnets live in, open at the foot of the fridge.
class MagnetTin extends StatefulWidget {
  const MagnetTin({super.key, required this.store, required this.onDone});
  final FlatStore store;
  final VoidCallback onDone;

  /// How much of the door it covers.
  static const double height = 290;

  @override
  State<MagnetTin> createState() => _MagnetTinState();
}

class _MagnetTinState extends State<MagnetTin> {
  DressPart _part = DressPart.stickers;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _TinPainter(),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 10, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text('Dress the door', style: Type.heading),
                        ),
                      ),
                      PressButton(label: 'Done', compact: true, onTap: widget.onDone),
                    ],
                  ),
                ),
                SizedBox(
                  height: 168,
                  child: ListenableBuilder(
                    listenable: widget.store,
                    builder: (context, _) => widget.store.hasFlat
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: DressPicker(store: widget.store, part: _part, strip: true),
                          )
                        : const SizedBox(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                  child: Segments<DressPart>(
                    options: {for (final p in DressPart.values) p: p.label},
                    value: _part,
                    onChanged: (p) => setState(() => _part = p),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _TinPainter extends CustomPainter {
  const _TinPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(r, Paint()..color = const Color(0xFFDCE4EE));
    // Looking down into it, the near wall is in shade.
    canvas.drawRect(
      Rect.fromLTWH(0, 10, size.width, 26),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x40161A3C), Color(0x00161A3C)],
        ).createShader(Rect.fromLTWH(0, 10, size.width, 26)),
    );
    final lip = Rect.fromLTWH(0, 0, size.width, 11);
    canvas.drawRect(
      lip,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: chromeColors,
          stops: chromeStops,
        ).createShader(lip),
    );
  }

  @override
  bool shouldRepaint(_TinPainter old) => false;
}
