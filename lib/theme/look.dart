import 'package:flutter/material.dart';

/// The biro. Every line, icon and letter in the app is this blue, taken from
/// the linework of the original SIZ cat.
const Color ink = Color(0xFF1F2766);
const Color biro = Color(0xFF2B3AAE);
const Color inkSoft = Color(0xFF555C86);
const Color paper = Color(0xFFFCFCF8);
const Color oweRed = Color(0xFFB23018);
const Color owedGreen = Color(0xFF12694A);
const Color thermal = Color(0xFF2E2F38);

/// A fridge colour, the wall it stands against and the page tint that goes
/// with it on the flat screens.
enum Enamel {
  pistachio('Pistachio', Color(0xFFB4D196), Color(0xFFD9EBC3), Color(0xFF7FA361), Color(0xFFF7D9D6), Color(0xFFEEF5E4)),
  butter('Butter', Color(0xFFF6D26A), Color(0xFFFFEBA8), Color(0xFFC79A2E), Color(0xFFCBE2E8), Color(0xFFFCF4D8)),
  tomato('Tomato', Color(0xFFD9452F), Color(0xFFF2755C), Color(0xFF92261A), Color(0xFFD5E6DC), Color(0xFFFBE9E5)),
  powder('Powder blue', Color(0xFFA3C6DF), Color(0xFFD0E5F3), Color(0xFF668FB0), Color(0xFFFBE3AE), Color(0xFFE8F1F7)),
  pink('Pink', Color(0xFFF2A9BC), Color(0xFFFCD2DC), Color(0xFFC06C86), Color(0xFFCFE3CF), Color(0xFFFCEBEF)),
  tangerine('Tangerine', Color(0xFFF08A3C), Color(0xFFFFBE85), Color(0xFFB0561B), Color(0xFFCBE5E6), Color(0xFFEAF4F4)),
  midnight('Midnight', Color(0xFF34427F), Color(0xFF6C7CC0), Color(0xFF1A2350), Color(0xFFF6E0A4), Color(0xFFE9ECF7)),
  steel('Steel', Color(0xFFBAC4CD), Color(0xFFE6EBEF), Color(0xFF78848F), Color(0xFFF6CFC7), Color(0xFFEDF0F3));

  const Enamel(this.label, this.base, this.light, this.deep, this.wall, this.page);
  final String label;
  final Color base;
  final Color light;
  final Color deep;
  final Color wall;
  final Color page;

  static Enamel of(String? name) =>
      values.firstWhere((e) => e.name == name, orElse: () => pistachio);
}

/// How the enamel is finished.
enum Finish {
  gloss('Gloss'),
  speckled('Speckled'),
  twoTone('Two-tone'),
  brushed('Brushed');

  const Finish(this.label);
  final String label;

  static Finish of(String? name) =>
      values.firstWhere((f) => f.name == name, orElse: () => gloss);
}

/// Sticky note paper: face, then the shaded strip where the glue is.
const List<(String, Color, Color)> notePapers = [
  ('Yellow', Color(0xFFFFE480), Color(0xFFF3D25F)),
  ('Pink', Color(0xFFFFBECB), Color(0xFFF2A5B5)),
  ('Aqua', Color(0xFFB4E5E1), Color(0xFF9AD3CE)),
  ('Green', Color(0xFFD3EBA4), Color(0xFFBFDB88)),
];

/// Magnet plastic. A flatmate is one of these everywhere in the app, always
/// with their initial, so colour is never the only clue.
class Plastic {
  const Plastic(this.face, this.side, this.mark);
  final Color face;
  final Color side;
  final Color mark;
}

const List<Plastic> plastics = [
  Plastic(Color(0xFFDD3F28), Color(0xFF8F2012), Colors.white),
  Plastic(Color(0xFF2C5FD3), Color(0xFF173A8C), Colors.white),
  Plastic(Color(0xFFF7B719), Color(0xFFB07C05), ink),
  Plastic(Color(0xFF168355), Color(0xFF0A5234), Colors.white),
  Plastic(Color(0xFFF2812A), Color(0xFFA94E0D), ink),
  Plastic(Color(0xFF0F7F92), Color(0xFF084E5A), Colors.white),
  Plastic(Color(0xFFD63D7E), Color(0xFF8C1E4D), Colors.white),
  Plastic(Color(0xFF7A4A2B), Color(0xFF472713), Colors.white),
];

Plastic plasticOf(int tint) => plastics[tint % plastics.length];

/// Names and notes are often in Hindi or Marathi.
const List<String> devanagari = ['AnekDeva'];

abstract final class Type {
  static const title = TextStyle(
    fontFamily: 'Bagel',
    fontFamilyFallback: devanagari,
    fontSize: 28,
    height: 1.1,
    color: ink,
  );
  static const heading = TextStyle(
    fontFamily: 'Bagel',
    fontFamilyFallback: devanagari,
    fontSize: 20,
    height: 1.15,
    color: ink,
  );
  static const body = TextStyle(
    fontFamily: 'Anek',
    fontFamilyFallback: devanagari,
    fontSize: 16,
    height: 1.35,
    color: ink,
    fontWeight: FontWeight.w400,
  );
  static const strong = TextStyle(
    fontFamily: 'Anek',
    fontFamilyFallback: devanagari,
    fontSize: 16,
    height: 1.3,
    color: ink,
    fontWeight: FontWeight.w600,
  );
  static const small = TextStyle(
    fontFamily: 'Anek',
    fontFamilyFallback: devanagari,
    fontSize: 14,
    height: 1.35,
    color: inkSoft,
    fontWeight: FontWeight.w500,
  );
  static const amount = TextStyle(
    fontFamily: 'Anek',
    fontFamilyFallback: devanagari,
    fontSize: 17,
    height: 1.2,
    color: ink,
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const hand = TextStyle(
    fontFamily: 'Kalam',
    fontSize: 17,
    height: 1.3,
    color: biro,
  );
  static const till = TextStyle(
    fontFamily: 'VT323',
    fontFamilyFallback: devanagari,
    fontSize: 16,
    height: 1.0,
    color: thermal,
  );
}

ThemeData sizTheme(Enamel enamel) => ThemeData(
  useMaterial3: true,
  fontFamily: 'Anek',
  scaffoldBackgroundColor: enamel.page,
  splashFactory: NoSplash.splashFactory,
  highlightColor: Colors.transparent,
  colorScheme: const ColorScheme.light(
    primary: ink,
    onPrimary: Colors.white,
    secondary: biro,
    onSecondary: Colors.white,
    surface: Colors.white,
    onSurface: ink,
    error: oweRed,
    outline: Color(0xFF8A90B5),
  ),
  textTheme: const TextTheme(
    bodyMedium: Type.body,
    bodyLarge: Type.body,
    bodySmall: Type.small,
    titleMedium: Type.strong,
    labelLarge: Type.strong,
  ),
  textSelectionTheme: const TextSelectionThemeData(
    cursorColor: biro,
    selectionColor: Color(0x332B3AAE),
    selectionHandleColor: biro,
  ),
);
