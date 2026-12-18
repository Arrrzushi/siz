import 'dart:ui';

import 'vector_art.dart';

const _steel = Color(0xFFD7E0E8);
const _steelDark = Color(0xFFA9B8C6);
const _water = Color(0xFF8CC7EC);
const _leaf = Color(0xFF45A566);
const _red = Color(0xFFE2503A);
const _yellow = Color(0xFFF7C23B);
const _white = Color(0xFFFFFFFF);

class ChoreKind {
  const ChoreKind(this.key, this.label, this.art, {this.points = 2, this.every = 7});
  final String key;
  final String label;
  final Art art;

  /// Sensible starting values when this is picked.
  final int points;
  final int every;
}

ChoreKind choreKind(String key) =>
    choreKinds.firstWhere((k) => k.key == key, orElse: () => choreKinds.first);

final List<ChoreKind> choreKinds = [
  ChoreKind(
    'bin',
    'Take out the bins',
    points: 1,
    every: 2,
    Art([
      const Layer('M16 25L48 25L45.2 55Q44.9 58 42 58L22 58Q19.1 58 18.8 55Z', fill: _leaf),
      const Layer('M16.8 25L22 25L24.4 56.6L22 56.6Q19.8 56.6 19.5 54Z', fill: Color(0x33FFFFFF), outline: false),
      const Layer('M25.5 33L26.6 50M32 33L32 50M38.5 33L37.4 50', detail: true),
      const Layer('M26 14L26 10.5Q26 8 28.5 8L35.5 8Q38 8 38 10.5L38 14'),
      const Layer('M15 14.5L49 14.5Q52 14.5 52 17.5L52 22Q52 25 49 25L15 25Q12 25 12 22L12 17.5Q12 14.5 15 14.5Z', fill: Color(0xFF8AD09A)),
    ]),
  ),
  ChoreKind(
    'dishes',
    'Wash the dishes',
    points: 2,
    every: 1,
    Art([
      Layer(circle(27, 35, 22), fill: _steel),
      Layer(circle(27, 35, 13.5), fill: _white, detail: true),
      const Layer('M18.5 32Q20.5 26.5 26 25.5', detail: true),
      const Layer('M38 33L58 33L55.4 55.4Q55.1 58 52.5 58L43.5 58Q40.9 58 40.6 55.4Z', fill: _steelDark),
      const Layer('M39.2 43L56.8 43', detail: true),
      Layer(circle(48, 18, 5), fill: _water),
      Layer(circle(56, 9.5, 3), fill: _water),
    ]),
  ),
  ChoreKind(
    'broom',
    'Sweep the floor',
    points: 2,
    every: 3,
    Art([
      const Layer('M30 30Q42 38 37 57Q22 61 6 48Q10 33 24 25Z', fill: _yellow),
      const Layer('M25 34Q20 42 18 53M30 37Q29 47 28 57M20 32Q13 39 11 46', detail: true),
      const Layer('M50.5 4.6Q53 3 55.2 5.2L58.6 8.2Q60.6 10.4 58.6 12.8L37 35L24 24Z', fill: _red),
      const Layer('M30.5 18.3L42.6 29.2', detail: true),
      const Layer('M36 13.4L47.4 24', detail: true),
    ]),
  ),
  ChoreKind(
    'laundry',
    'Do the laundry',
    points: 3,
    every: 7,
    Art([
      const Layer('M16 6L48 6Q53 6 53 11L53 53Q53 58 48 58L16 58Q11 58 11 53L11 11Q11 6 16 6Z', fill: _white),
      const Layer('M16 6L48 6Q53 6 53 11L53 18L11 18L11 11Q11 6 16 6Z', fill: _steel),
      Layer(circle(32, 38, 14), fill: _steelDark),
      Layer(circle(32, 38, 9.5), fill: _white, detail: true),
      const Layer('M22.6 38Q27 34 32 38Q37 42 41.4 38Q41 47.5 32 47.5Q23 47.5 22.6 38Z', fill: _water, detail: true),
      const Layer('M18 12L25 12', detail: true),
      Layer(circle(44.5, 12, 2), fill: _red, detail: true),
    ]),
  ),
  ChoreKind(
    'bathroom',
    'Clean the bathroom',
    points: 4,
    every: 7,
    Art([
      const Layer('M13 27Q14 6 32 6Q50 6 51 27'),
      const Layer('M10 27L54 27L49.6 54.5Q49 58 45.5 58L18.5 58Q15 58 14.4 54.5Z', fill: Color(0xFF5B8FE0)),
      const Layer('M12 38L52 38', detail: true),
      const Layer('M8 27Q6 19 14 19Q17 12 24 16Q30 10 36 16Q43 12 47 19Q57 18 56 27Z', fill: _white),
      Layer(circle(22, 22.5, 1.6), detail: true),
      Layer(circle(40, 21.5, 2), detail: true),
    ]),
  ),
  ChoreKind(
    'cook',
    'Cook dinner',
    points: 3,
    every: 1,
    Art([
      const Layer('M8 31L50 31L50 49Q50 58 41 58L17 58Q8 58 8 49Z', fill: _steel),
      const Layer('M50 34L61 34Q62.5 34 62.5 36.5Q62.5 39 61 39L50 39Z', fill: ink2),
      const Layer('M10 31Q11 20 29 20Q47 20 48 31Z', fill: _steelDark),
      const Layer('M25 20L25 15Q25 13 27 13L31 13Q33 13 33 15L33 20Z', fill: _red),
      const Layer('M14 42L14 48', detail: true),
      const Layer('M22 8Q19 5 22 2M36 8Q33 5 36 2'),
    ]),
  ),
  ChoreKind(
    'plants',
    'Water the plants',
    points: 1,
    every: 3,
    Art([
      const Layer('M31 42Q12 41 10 23Q27 22 32 37Z', fill: _leaf),
      const Layer('M33 42Q52 37 54 17Q36 18 32 34Z', fill: Color(0xFF6CC07F)),
      const Layer('M32 36Q22 22 32 6Q42 22 32 36Z', fill: _leaf),
      const Layer('M32 42L32 22M30 38Q24 31 18 28M35 35Q41 27 47 23', detail: true),
      const Layer('M15 41L49 41Q50 41 50 42L50 46Q50 47 49 47L15 47Q14 47 14 46L14 42Q14 41 15 41Z', fill: Color(0xFFE98A55)),
      const Layer('M18 47L46 47L43.4 56.5Q43 58 41.4 58L22.6 58Q21 58 20.6 56.5Z', fill: Color(0xFFD96F3C)),
    ]),
  ),
  ChoreKind(
    'gas',
    'Book the gas cylinder',
    points: 1,
    every: 30,
    Art([
      const Layer('M22 17L22 8Q22 6 24 6L40 6Q42 6 42 8L42 17'),
      const Layer('M28 17L28 12.5L36 12.5L36 17Z', fill: _yellow),
      const Layer('M12 29Q12 17 25 17L39 17Q52 17 52 29L52 50Q52 55 47 55L17 55Q12 55 12 50Z', fill: _red),
      const Layer('M12 36L52 36', detail: true),
      const Layer('M18 25Q19.5 22 24 22', detail: true),
      const Layer('M16 55L48 55L48 58Q48 60 46 60L18 60Q16 60 16 58Z', fill: Color(0xFFA7301E)),
    ]),
  ),
  ChoreKind(
    'water',
    'Change the water can',
    points: 2,
    every: 4,
    Art([
      const Layer('M26 5L38 5Q39.5 5 39.5 6.5L39.5 11Q39.5 12.5 38 12.5L26 12.5Q24.5 12.5 24.5 11L24.5 6.5Q24.5 5 26 5Z', fill: _white),
      const Layer('M26.5 12.5L37.5 12.5Q38 18 45 20Q50 21.5 50 27L50 53Q50 58 45 58L19 58Q14 58 14 53L14 27Q14 21.5 19 20Q26 18 26.5 12.5Z', fill: _water),
      const Layer('M14 32Q32 36 50 32M14 42Q32 46 50 42', detail: true),
      const Layer('M19.5 26L19.5 28.5M19.5 37L19.5 39M19.5 47L19.5 51', detail: true),
    ]),
  ),
  ChoreKind(
    'market',
    'Buy vegetables',
    points: 2,
    every: 4,
    Art([
      const Layer('M18 27Q10 18 15 8Q24 10 25 26Z', fill: _leaf),
      const Layer('M25 27Q20 12 30 4Q38 14 33 27Z', fill: Color(0xFF6CC07F)),
      const Layer('M36 27Q35 16 45 12Q49 14 47 27Z', fill: Color(0xFFF08A3C)),
      const Layer('M10 26L54 26L51.2 55Q50.9 58 48 58L16 58Q13.1 58 12.8 55Z', fill: Color(0xFFF3D9A4)),
      const Layer('M22 26Q21 44 32 44Q43 44 42 26'),
    ]),
  ),
];

const ink2 = Color(0xFF39407A);
