import 'package:flutter/material.dart';

import '../fridge/door_paint.dart';
import '../theme/look.dart';
import '../widgets/controls.dart';

/// Little fridge doors to choose a colour from.
class EnamelPicker extends StatelessWidget {
  const EnamelPicker({super.key, required this.value, required this.onChanged});
  final Enamel value;
  final ValueChanged<Enamel> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final row in [Enamel.values.take(4), Enamel.values.skip(4)])
        Row(
          children: [
            for (final e in row)
              Expanded(
                child: Press(
                  onTap: () => onChanged(e),
                  selected: e == value,
                  label: e.label,
                  radius: 14,
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Container(
                      height: 70,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: e == value ? ink : Colors.transparent,
                          width: 2.6,
                        ),
                      ),
                      child: CustomPaint(painter: _MiniDoor(e), child: const SizedBox.expand()),
                    ),
                  ),
                ),
              ),
          ],
        ),
      const SizedBox(height: 4),
      Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Text(value.label, style: Type.small.copyWith(color: ink)),
      ),
    ],
  );
}

class _MiniDoor extends CustomPainter {
  const _MiniDoor(this.enamel);
  final Enamel enamel;

  @override
  void paint(Canvas canvas, Size size) {
    // Always the same part of the door, however wide the swatch is.
    final k = size.width / 260;
    final big = Size(260, size.height / k);
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(9)));
    canvas.scale(k);
    DoorPainter(enamel).paint(canvas, big);
  }

  @override
  bool shouldRepaint(_MiniDoor old) => old.enamel != enamel;
}
