import 'package:flutter/painting.dart';

import '../../theme/look.dart';
import '../magnets.dart';
import '../paper.dart';
import 'cat_art.dart';
import 'vector_art.dart';

/// A vinyl sticker for the door.
class Sticker {
  const Sticker(this.key, this.label, {this.art, this.words, this.paper = 0});
  final String key;
  final String label;

  /// A drawing, or [words] set in the magnet letters. With neither, the cat.
  final Art? art;
  final List<String>? words;
  final int paper;

  Size get size => words == null ? const Size(78, 78) : const Size(106, 62);

  Baked bake(double scale) => Baked.draw(size, scale, paint);

  void paint(Canvas c) {
    if (words != null) return _banner(c);
    final art = this.art;
    if (art == null) {
      // The cat cuts its own outline out of white vinyl.
      c.drawCircle(const Offset(39, 39), 38, Paint()..color = const Color(0xFFFFFFFF));
      c.save();
      c.translate(4, 4);
      const CatDiscPainter().paint(c, const Size(70, 70));
      c.restore();
      return;
    }
    c.save();
    c.translate(7, 7);
    art
      ..paintSilhouette(c, const Color(0xFFFFFFFF), by: 4.8)
      ..paint(c);
    c.restore();
  }

  /// The faint line round a sticker that is still on its backing sheet.
  void paintCutLine(Canvas c) {
    const line = Color(0xFFB6C0D4);
    if (words != null) {
      c.drawPath(
        _ribbon,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    } else if (art == null) {
      c.drawCircle(const Offset(39, 39), 39, Paint()..color = line);
    } else {
      c.save();
      c.translate(7, 7);
      art!.paintSilhouette(c, line, by: 5.7);
      c.restore();
    }
  }

  static final Path _ribbon = Path()
    ..moveTo(10, 8)
    ..quadraticBezierTo(53, 0, 96, 8)
    ..quadraticBezierTo(104, 10, 103, 18)
    ..lineTo(99, 49)
    ..quadraticBezierTo(98, 56, 90, 55)
    ..quadraticBezierTo(53, 50, 16, 55)
    ..quadraticBezierTo(8, 56, 7, 49)
    ..lineTo(3, 18)
    ..quadraticBezierTo(2, 10, 10, 8)
    ..close();

  void _banner(Canvas c) {
    final face = plastics[paper];
    final path = _ribbon;
    c.drawPath(path, Paint()..color = const Color(0xFFFFFFFF));
    c.save();
    c.translate(53, 30);
    c.scale(.92, .88);
    c.translate(-53, -30);
    c.drawPath(path, Paint()..color = face.face);
    c.restore();
    final lines = words!;
    var y = lines.length == 1 ? 20.0 : 12.0;
    for (final w in lines) {
      final t = layText(
        w,
        shrinkToFit(
          w,
          Type.heading.copyWith(fontSize: lines.length == 1 ? 21 : 17.5, height: 1, color: face.mark),
          84,
        ),
        max: 92,
      );
      t.paint(c, Offset(53 - t.width / 2, y));
      y += 18;
    }
  }

  static Sticker of(String key) =>
      stickers.firstWhere((s) => s.key == key, orElse: () => stickers.first);
}

const _white = Color(0xFFFFFFFF);
const _face = 'M26 36L26.1 36M38 36L38.1 36';
const _smile = 'M29.5 39.5Q32 42 34.5 39.5';

final List<Sticker> stickers = [
  const Sticker('cat', 'Cat with boba'),
  Sticker(
    'boba',
    'Boba',
    art: Art([
      const Layer('M34 2L39 3L36 17L31 17Z', fill: Color(0xFFE2503A)),
      const Layer('M16 19L48 19L43.6 56Q43.2 60 39 60L25 60Q20.8 60 20.4 56Z', fill: Color(0xFFEFC199)),
      const Layer('M16.2 21L47.8 21L46.8 29Q39 33 32 29.5Q25 26 17.2 29Z', fill: Color(0xFFFFF3E2), outline: false),
      Layer(circle(26, 54, 2.7), fill: const Color(0xFF4A2A1E), outline: false),
      Layer(circle(32.5, 55.5, 2.7), fill: const Color(0xFF4A2A1E), outline: false),
      Layer(circle(38.6, 53.6, 2.7), fill: const Color(0xFF4A2A1E), outline: false),
      Layer(circle(29, 49, 2.7), fill: const Color(0xFF4A2A1E), outline: false),
      Layer(circle(36, 48.6, 2.7), fill: const Color(0xFF4A2A1E), outline: false),
      const Layer('M14 14L50 14Q52 14 52 16.5Q52 19 50 19L14 19Q12 19 12 16.5Q12 14 14 14Z', fill: _white),
      const Layer(_face, weight: 3.8),
      const Layer(_smile, weight: 2),
    ]),
  ),
  Sticker(
    'chai',
    'Cutting chai',
    art: Art([
      const Layer('M25 11Q21 7.5 25 4M34 11Q30 7.5 34 4M43 11Q39 7.5 43 4', weight: 2.2),
      const Layer('M17 16L47 16L42.6 56.6Q42.2 60 38.6 60L25.4 60Q21.8 60 21.4 56.6Z', fill: Color(0xFFE9F4F7)),
      const Layer('M18.2 26L45.8 26L42.6 56.6Q42.2 60 38.6 60L25.4 60Q21.8 60 21.4 56.6Z', fill: Color(0xFFC77F3E)),
      const Layer('M24.5 31L26.4 54', weight: 2, detail: true),
      const Layer('M32 31L32 54', weight: 2, detail: true),
      const Layer('M39.5 31L37.6 54', weight: 2, detail: true),
    ]),
  ),
  Sticker(
    'samosa',
    'Samosa',
    art: Art([
      const Layer('M32 6Q37 6 39.5 11L58 49Q61 58 52 58L12 58Q3 58 6 49L24.5 11Q27 6 32 6Z', fill: Color(0xFFE9A33C)),
      const Layer('M10 49Q32 42 54 49', weight: 2),
      const Layer('M15 53L15.1 53M24 51L24.1 51M33 50.4L33.1 50.4M42 51L42.1 51M50 53L50.1 53', weight: 2.6),
      const Layer('M31 13Q26 20 22 29', weight: 2.4),
      const Layer('M27 33L27.1 33M38 33L38.1 33', weight: 3.8),
      const Layer('M30 37Q32.5 39.6 35 37', weight: 2),
    ]),
  ),
  Sticker(
    'momo',
    'Momo',
    art: Art([
      const Layer('M7 45Q6 28 22 20Q26 12 32 12Q38 12 42 20Q58 28 57 45Q56 58 32 58Q8 58 7 45Z', fill: Color(0xFFFFF4E3)),
      const Layer('M32 13Q29 24 18 31M32 13Q32 22 31 29M32 13Q36 24 46 31', weight: 2.2),
      Layer(circle(17.5, 46, 3.6, 2.4), fill: const Color(0xFFFFB3A6), outline: false),
      Layer(circle(46.5, 46, 3.6, 2.4), fill: const Color(0xFFFFB3A6), outline: false),
      const Layer('M25 42L25.1 42M39 42L39.1 42', weight: 4),
      const Layer('M29 46Q32 49 35 46', weight: 2.2),
    ]),
  ),
  Sticker(
    'auto',
    'Auto',
    art: Art([
      const Layer('M10 36L15 15Q16.2 10 21 10L42 10Q47 10 48.6 15L55 36Z', fill: Color(0xFFF8C63F)),
      const Layer('M18 35L21 18L31 18L31 35Z', fill: Color(0xFF6B4630)),
      const Layer('M36 18L42 18Q44 18 44.8 20L49 32L36 32Z', fill: Color(0xFFD2ECF5)),
      const Layer('M7 36L55 36L58.4 43Q60 52 53 52L10 52Q5 52 5 46Z', fill: Color(0xFF3B9A5E)),
      Layer(circle(17, 53, 7), fill: const Color(0xFF2B2D3A)),
      Layer(circle(47, 53, 7), fill: const Color(0xFF2B2D3A)),
      Layer(circle(17, 53, 2.2), fill: _white, outline: false),
      Layer(circle(47, 53, 2.2), fill: _white, outline: false),
      const Layer('M26 43L38 43', weight: 2.2),
    ]),
  ),
  Sticker(
    'mango',
    'Mango',
    art: Art([
      const Layer('M35 15Q53 15 57 32Q60 52 39 58Q17 62 8 46Q2 31 17 23Q27 20 35 15Z', fill: Color(0xFFF9AE36)),
      const Layer('M39 56Q54 50 54 34Q59 52 39 58Z', fill: Color(0xFFEF7E35), outline: false),
      const Layer('M35 15Q37 4 54 5Q51 17 35 15Z', fill: Color(0xFF45A566)),
      const Layer('M14 35Q17 29 24 27', weight: 2.4),
    ]),
  ),
  Sticker(
    'ball',
    'Cricket ball',
    art: Art([
      Layer(circle(32, 32, 25), fill: const Color(0xFFC6392A)),
      const Layer('M22 10Q34 32 22 54M30 8Q42 32 30 56', weight: 2),
      const Layer('M23 17L29 14.6M25.6 24L32 22M27 32L33.6 32M25.6 40L32 42M23 47L29 49.4', weight: 2),
    ]),
  ),
  Sticker(
    'heart',
    'Heart',
    art: Art([
      const Layer('M32 58Q4 40 6 22Q8 8 20 8Q29 8 32 17Q35 8 44 8Q56 8 58 22Q60 40 32 58Z', fill: Color(0xFFE2503A)),
      const Layer('M14 24Q14 16 21 15', weight: 3),
    ]),
  ),
  Sticker(
    'star',
    'Star',
    art: Art([
      const Layer('M32 5Q34 5 35.4 8L40.4 21L55 22.4Q60 23.4 56.6 27L46 36.6L49.4 51Q50 56.4 45.4 54.4L32 46.6L18.6 54.4Q14 56.4 14.6 51L18 36.6L7.4 27Q4 23.4 9 22.4L23.6 21L28.6 8Q30 5 32 5Z', fill: Color(0xFFF8C63F)),
      const Layer('M27 31L27.1 31M37 31L37.1 31', weight: 3.8),
      const Layer('M29.6 35Q32 37.4 34.4 35', weight: 2),
    ]),
  ),
  Sticker(
    'bolt',
    'Bolt',
    art: Art([
      const Layer('M37 3L11 35Q10 37 12.4 37L27 37L22.4 58Q22.4 61 25 59L52.6 26.6Q54 24 51 24L37 24L41 5Q41 1 37 3Z', fill: Color(0xFF2C5FD3)),
      const Layer('M33 13L21 29', weight: 2.6),
    ]),
  ),
  const Sticker('math', 'Math is overrated', words: ['Math is', 'overrated'], paper: 1),
  const Sticker('turn', 'Not my turn', words: ['Not my', 'turn'], paper: 6),
  const Sticker('mine', 'Mine', words: ['Mine!'], paper: 3),
];
