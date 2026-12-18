import 'dart:ui';

import 'vector_art.dart';

/// Things that stand on a shelf. The floor is y = 60.
class Grocery {
  const Grocery(this.words, this.art);
  final List<String> words;
  final Art art;
}

/// Finds a drawing for what someone typed. Anything unknown gets a plain jar
/// or a plain carton, chosen from the name so it never changes.
Art groceryArt(String name) {
  final text = ' ${name.toLowerCase()} ';
  for (final g in _groceries) {
    for (final w in g.words) {
      if (RegExp('\\b${RegExp.escape(w)}').hasMatch(text)) return g.art;
    }
  }
  final sum = name.toLowerCase().codeUnits.fold(0, (a, b) => a + b);
  return _plain[sum % _plain.length];
}

const _white = Color(0xFFFFFFFF);
const _leaf = Color(0xFF45A566);

final List<Art> _plain = [
  Art([
    const Layer('M17 12L47 12L47 20L17 20Z', fill: Color(0xFFDD6A4B)),
    const Layer('M18 20L46 20Q50 22 50 28L50 55Q50 60 45 60L19 60Q14 60 14 55L14 28Q14 22 18 20Z', fill: Color(0xFFE3F0F2)),
    const Layer('M14 32L50 32L50 50L14 50Z', fill: _white, detail: true),
    const Layer('M21 39L43 39M21 44L35 44', detail: true),
  ]),
  Art([
    const Layer('M14 16L50 16L50 60L14 60Z', fill: Color(0xFFF1B45A)),
    const Layer('M14 16L20 6L44 6L50 16Z', fill: Color(0xFFF8D08E)),
    const Layer('M20 28L44 28L44 46L20 46Z', fill: _white, detail: true),
    const Layer('M25 34L39 34M25 40L34 40', detail: true),
  ]),
];

final List<Grocery> _groceries = [
  Grocery(
    ['milk', 'doodh', 'amul taaza', 'toned'],
    Art([
      const Layer('M16 12Q32 16 48 12L50 56Q50 60 46 60L18 60Q14 60 14 56Z', fill: _white),
      const Layer('M14.9 34Q23 28 32 34Q41 40 49.1 34L50 56Q50 60 46 60L18 60Q14 60 14 56Z', fill: Color(0xFF4E8FE0), detail: true),
      const Layer('M16 12Q32 16 48 12L50 56Q50 60 46 60L18 60Q14 60 14 56Z'),
      const Layer('M16 17.5Q32 21.5 48 17.5', detail: true),
      const Layer('M24 46L24 53M30 44L30 53', detail: true),
    ]),
  ),
  Grocery(
    ['egg', 'anda'],
    Art([
      const Layer('M12 44Q11 28 19.5 28Q28 28 27 44Z', fill: Color(0xFFF7E3C9)),
      const Layer('M25 44Q24 26 32.5 26Q41 26 40 44Z', fill: _white),
      const Layer('M38 44Q37 28 45.5 28Q54 28 53 44Z', fill: Color(0xFFF0CFA4)),
      const Layer('M6 42L59 42L55 57Q54.2 60 51 60L14 60Q10.8 60 10 57Z', fill: Color(0xFF9FA8B8)),
      const Layer('M22 42Q24 50 22 60M43 42Q41 50 43 60', detail: true),
    ]),
  ),
  Grocery(
    ['bread', 'pav', 'bun', 'toast'],
    Art([
      const Layer('M10 30Q6 16 20 16L44 16Q58 16 54 30L54 56Q54 60 50 60L14 60Q10 60 10 56Z', fill: Color(0xFFE2A558)),
      const Layer('M16 32Q12 22 22 22L42 22Q52 22 48 32L48 54L16 54Z', fill: Color(0xFFFBE7BF), detail: true),
      const Layer('M25 32L25 35M37 30L37 33M31 42L31 45', detail: true),
    ]),
  ),
  Grocery(
    ['onion', 'pyaz', 'pyaaz'],
    Art([
      const Layer('M32 22Q28 14 32 6Q37 12 34 22Z', fill: Color(0xFFE9C590)),
      const Layer('M32 20Q55 26 53 42Q51 60 32 60Q13 60 11 42Q9 26 32 20Z', fill: Color(0xFFC9537F)),
      const Layer('M32 21Q20 34 25 59M32 21Q44 34 39 59', detail: true),
    ]),
  ),
  Grocery(
    ['tomato', 'tamatar', 'ketchup'],
    Art([
      const Layer('M32 24Q55 16 56 38Q56 60 32 60Q8 60 8 38Q9 16 32 24Z', fill: Color(0xFFE4472F)),
      const Layer('M32 25L20 19L28 17L32 9L36 17L45 18Z', fill: _leaf),
      const Layer('M15 38Q15 32 19 30', detail: true),
    ]),
  ),
  Grocery(
    ['paneer', 'tofu', 'butter', 'cheese'],
    Art([
      const Layer('M8 34L40 34L40 60L8 60Z', fill: _white),
      const Layer('M8 34L22 24L56 24L40 34Z', fill: Color(0xFFF4F6F0)),
      const Layer('M40 34L56 24L56 48L40 60Z', fill: Color(0xFFD9E2DA)),
      const Layer('M8 43L40 43L40 52L8 52Z', fill: Color(0xFF4FA56B), detail: true),
    ]),
  ),
  Grocery(
    ['curd', 'dahi', 'yog', 'lassi', 'cream'],
    Art([
      const Layer('M12 26L52 26L46.8 56.6Q46.2 60 43 60L21 60Q17.8 60 17.2 56.6Z', fill: _white),
      const Layer('M13.6 36L50.4 36L48.2 49L15.8 49Z', fill: Color(0xFF7CC3E8), detail: true),
      const Layer('M10 20L54 20Q56 20 56 23Q56 26 54 26L10 26Q8 26 8 23Q8 20 10 20Z', fill: Color(0xFF4E8FE0)),
      const Layer('M12 26L52 26L46.8 56.6Q46.2 60 43 60L21 60Q17.8 60 17.2 56.6Z'),
    ]),
  ),
  Grocery(
    ['oil', 'tel', 'ghee'],
    Art([
      const Layer('M27 4L37 4L37 12L27 12Z', fill: Color(0xFF2F9A5B)),
      const Layer('M27 12L37 12L38 19Q49 24 49 32L49 55Q49 60 44 60L20 60Q15 60 15 55L15 32Q15 24 26 19Z', fill: Color(0xFFF7C531)),
      const Layer('M15 35L49 35L49 52L15 52Z', fill: _white, detail: true),
      const Layer('M32 39Q38 46 32 48.5Q26 46 32 39Z', fill: Color(0xFFF7C531), detail: true),
    ]),
  ),
  Grocery(
    ['coffee', 'tea', 'chai', 'jam', 'honey', 'pickle', 'achar', 'peanut'],
    Art([
      const Layer('M18 10L46 10Q48 10 48 12L48 19L16 19L16 12Q16 10 18 10Z', fill: Color(0xFF2F9A5B)),
      const Layer('M18 19L46 19Q51 22 51 28L51 55Q51 60 46 60L18 60Q13 60 13 55L13 28Q13 22 18 19Z', fill: Color(0xFF8A4E2C)),
      const Layer('M13 31L51 31L51 49L13 49Z', fill: Color(0xFFFBE7BF), detail: true),
      const Layer('M25 37L37 37L36 45L26 45ZM37 39Q41 39 40 42Q39.4 43.6 36.6 43', fill: _white, detail: true),
    ]),
  ),
  Grocery(
    ['atta', 'rice', 'chawal', 'flour', 'maida', 'dal', 'sugar', 'salt'],
    Art([
      const Layer('M14 16Q11 10 16 8L48 8Q53 10 50 16Q55 34 53 56Q53 60 49 60L15 60Q11 60 11 56Q9 34 14 16Z', fill: Color(0xFFF3D9A4)),
      const Layer('M14 16L50 16', detail: true),
      const Layer('M32 52L32 28M32 34Q25 33 25 26Q32 27 32 34ZM32 34Q39 33 39 26Q32 27 32 34ZM32 43Q25 42 25 35Q32 36 32 43ZM32 43Q39 42 39 35Q32 36 32 43Z', detail: true),
    ]),
  ),
  Grocery(
    ['banana', 'kela'],
    Art([
      const Layer('M44 8Q50 6 50 12Q60 34 42 50Q28 62 10 57Q6 55 9 51Q30 48 38 34Q44 22 42 12Z', fill: Color(0xFFF8CF3A)),
      const Layer('M46 14Q52 34 38 46Q27 55 14 54', detail: true),
    ]),
  ),
  Grocery(
    ['soap', 'vim', 'dish', 'shampoo', 'detergent', 'surf', 'harpic', 'cleaner', 'toilet', 'tissue'],
    Art([
      const Layer('M28 4L40 4L40 8L34 8L34 14L28 14Z', fill: _white),
      const Layer('M24 14L40 14L40 20Q50 24 50 32L50 55Q50 60 45 60L19 60Q14 60 14 55L14 32Q14 24 24 20Z', fill: Color(0xFF57BFA7)),
      const Layer('M20 36L44 36L44 51L20 51Z', fill: _white, detail: true),
      Layer(circle(28, 43.5, 3), detail: true),
      Layer(circle(36, 42, 2), detail: true),
    ]),
  ),
  Grocery(
    ['coke', 'soda', 'beer', 'cola', 'juice', 'sprite', 'thums', 'limca', 'drink', 'can'],
    Art([
      const Layer('M18 14L22 8L42 8L46 14L46 55L42 60L22 60L18 55Z', fill: Color(0xFFDD3F28)),
      const Layer('M18 14L46 14M18 55L46 55', detail: true),
      const Layer('M18 42Q32 28 46 34L46 24Q30 22 18 34Z', fill: _white, detail: true),
      const Layer('M18 14L22 8L42 8L46 14L46 55L42 60L22 60L18 55Z'),
    ]),
  ),
  Grocery(
    ['chips', 'maggi', 'snack', 'biscuit', 'namkeen', 'noodle', 'kurkure', 'cookie'],
    Art([
      const Layer('M13 10L19 13L25 10L32 13L39 10L45 13L51 10Q48 34 51 60L45 57L39 60L32 57L25 60L19 57L13 60Q16 34 13 10Z', fill: Color(0xFFF7B719)),
      Layer(circle(32, 35, 11, 8), fill: Color(0xFFDD3F28), detail: true),
      const Layer('M26 36Q32 30 38 35', detail: true),
    ]),
  ),
  Grocery(
    ['coriander', 'dhania', 'spinach', 'palak', 'mint', 'salad', 'veg', 'sabzi', 'greens', 'methi', 'capsicum', 'lemon'],
    Art([
      const Layer('M27 60L22 34M32 60L32 32M37 60L43 34'),
      const Layer('M22 38Q8 38 8 26Q10 18 18 20Q18 8 30 10Q38 4 44 13Q55 12 55 23Q58 35 43 37Q33 42 22 38Z', fill: _leaf),
      const Layer('M18 28Q22 24 26 28M32 20Q36 16 40 21M38 30Q43 26 47 29', detail: true),
      const Layer('M24 46L40 46L39 52L25 52Z', fill: Color(0xFFDD3F28)),
    ]),
  ),
  Grocery(
    ['potato', 'aloo'],
    Art([
      const Layer('M24 22Q44 18 54 36Q58 58 36 60Q10 62 9 43Q9 27 24 22Z', fill: Color(0xFFD9AE6B)),
      const Layer('M22 36L25 37M38 32L40 34M42 48L44 47M27 49L29 51', detail: true),
    ]),
  ),
];
