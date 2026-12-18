// Draws every app icon from the cat in lib/fridge/art/cat_art.dart.
//
//   flutter test tool/make_icons.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siz/fridge/art/cat_art.dart';
import 'package:siz/fridge/magnets.dart';
import 'package:siz/theme/look.dart';

Future<void> _save(
  String path,
  double size,
  void Function(Canvas canvas, double size) draw,
) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder), size);
  final image = await recorder.endRecording().toImage(size.round(), size.round());
  final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(png.buffer.asUint8List());
}

/// Edge to edge: pink behind the cat, for platforms that cut their own shape.
void _full(Canvas c, double s) {
  c.drawRect(Rect.fromLTWH(0, 0, s, s), Paint()..color = catPink);
  const CatDiscPainter().paint(c, Size(s, s));
}

/// The cat as a magnet on enamel.
void _magnet(Canvas c, double s) {
  final r = Rect.fromLTWH(0, 0, s, s);
  c.drawRRect(
    RRect.fromRectAndRadius(r, Radius.circular(s * .22)),
    Paint()..color = Enamel.pistachio.base,
  );
  paintCatMagnet(c, Offset(s / 2, s * .485), s * .4);
}

void _disc(Canvas c, double s) => const CatDiscPainter().paint(c, Size(s, s));

/// Adaptive icons are cropped to the middle two thirds.
void _foreground(Canvas c, double s) {
  c.translate(s * .17, s * .17);
  const CatDiscPainter().paint(c, Size(s * .66, s * .66));
}

void main() {
  testWidgets('icons', (tester) async {
    await tester.runAsync(() async {
      const res = 'android/app/src/main/res';
      for (final (name, scale) in const [
        ('mdpi', 1.0),
        ('hdpi', 1.5),
        ('xhdpi', 2.0),
        ('xxhdpi', 3.0),
        ('xxxhdpi', 4.0),
      ]) {
        await _save('$res/mipmap-$name/ic_launcher.png', 48 * scale, _magnet);
        await _save('$res/mipmap-$name/ic_launcher_round.png', 108 * scale, _disc);
        await _save('$res/mipmap-$name/ic_launcher_foreground.png', 108 * scale, _foreground);
      }

      await _save('web/favicon.png', 64, _disc);
      for (final s in const [192.0, 512.0]) {
        await _save('web/icons/Icon-${s.round()}.png', s, _magnet);
        await _save('web/icons/Icon-maskable-${s.round()}.png', s, _full);
      }

      const ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
      for (final f in Directory(ios).listSync().whereType<File>()) {
        final m = RegExp(r'Icon-App-([\d.]+)x[\d.]+@(\d)x\.png$').firstMatch(f.path);
        if (m == null) continue;
        await _save(f.path, double.parse(m[1]!) * int.parse(m[2]!), _full);
      }
    });
  });
}
