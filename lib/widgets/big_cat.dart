import 'package:flutter/widgets.dart';

import '../fridge/magnets.dart';

/// The cat as a fridge magnet at any size, shadow included.
class BigCatMagnet extends StatelessWidget {
  const BigCatMagnet({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _Painter());
}

class _Painter extends CustomPainter {
  const _Painter();

  @override
  void paint(Canvas canvas, Size size) => paintCatMagnet(
    canvas,
    Offset(size.width / 2, size.height / 2),
    size.width * .46,
  );

  @override
  bool shouldRepaint(_Painter old) => false;
}
