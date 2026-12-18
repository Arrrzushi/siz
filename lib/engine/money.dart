/// Money is always an integer count of the smallest unit (paise, cents, yen).
/// Nothing in the app stores or adds amounts as floating point.
library;

enum Currency {
  inr('INR', '₹', 'Rs ', 2, indianGrouping: true, label: 'Indian rupee'),
  usd('USD', r'$', r'$', 2, label: 'US dollar'),
  eur('EUR', '€', '€', 2, label: 'Euro'),
  gbp('GBP', '£', '£', 2, label: 'British pound'),
  aed('AED', 'AED ', 'AED ', 2, label: 'UAE dirham'),
  sgd('SGD', r'S$', r'S$', 2, label: 'Singapore dollar'),
  jpy('JPY', '¥', '¥', 0, label: 'Japanese yen');

  const Currency(
    this.code,
    this.symbol,
    this.receiptSymbol,
    this.decimals, {
    this.indianGrouping = false,
    required this.label,
  });

  final String code;
  final String symbol;

  /// What a till would print. Most Indian thermal printers have no ₹ glyph.
  final String receiptSymbol;
  final int decimals;
  final bool indianGrouping;
  final String label;

  int get unit => switch (decimals) {
    0 => 1,
    2 => 100,
    _ => throw StateError('Unsupported decimals: $decimals'),
  };

  static Currency fromCode(String? code) =>
      values.firstWhere((c) => c.code == code, orElse: () => inr);
}

/// Groups digits the Indian way (12,34,567) or in threes (1,234,567).
String groupDigits(String digits, {required bool indian}) {
  if (digits.length <= 3) return digits;
  final tail = digits.substring(digits.length - 3);
  var head = digits.substring(0, digits.length - 3);
  final size = indian ? 2 : 3;
  final parts = <String>[tail];
  while (head.length > size) {
    parts.insert(0, head.substring(head.length - size));
    head = head.substring(0, head.length - size);
  }
  if (head.isNotEmpty) parts.insert(0, head);
  return parts.join(',');
}

/// Formats minor units. Whole amounts drop the decimals unless [exact] is set.
String formatMoney(
  int minor,
  Currency currency, {
  bool symbol = true,
  bool exact = false,
  bool receipt = false,
}) {
  final abs = minor.abs();
  final whole = groupDigits(
    (abs ~/ currency.unit).toString(),
    indian: currency.indianGrouping,
  );
  final rest = abs % currency.unit;
  final showRest = currency.decimals > 0 && (exact || rest != 0);
  final fraction = showRest
      ? '.${rest.toString().padLeft(currency.decimals, '0')}'
      : '';
  final mark = symbol
      ? (receipt ? currency.receiptSymbol : currency.symbol)
      : '';
  return '${minor < 0 ? '-' : ''}$mark$whole$fraction';
}

/// Largest amount the app accepts: 99,99,99,999 units. It keeps every total
/// well inside the integers a browser can represent exactly.
const int maxWholeUnits = 999999999;

/// Reads what a person typed ("1,240.5", "₹ 99") without going through a
/// double. Returns null when it is not a valid amount for the currency.
int? parseMoney(String input, Currency currency) {
  var text = input.trim();
  for (final mark in [currency.receiptSymbol.trim(), currency.symbol.trim()]) {
    if (mark.isNotEmpty && text.startsWith(mark)) {
      text = text.substring(mark.length);
    }
  }
  text = text.replaceAll(RegExp(r'[,\s]'), '');
  final match = RegExp(r'^(\d*)(?:\.(\d*))?$').firstMatch(text);
  if (match == null) return null;
  final whole = match.group(1)!;
  final fraction = match.group(2) ?? '';
  if (whole.isEmpty && fraction.isEmpty) return null;
  if (fraction.length > currency.decimals) return null;
  if (whole.length > 12) return null;
  final units = int.parse(whole.isEmpty ? '0' : whole);
  if (units > maxWholeUnits) return null;
  final minor = currency.decimals == 0
      ? 0
      : int.parse(fraction.padRight(currency.decimals, '0'));
  return units * currency.unit + minor;
}
