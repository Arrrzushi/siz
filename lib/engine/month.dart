/// What one month came to. Everything on the month-end receipt is worked out
/// here, in whole paise, from the bills and chores themselves.
library;

import '../models/models.dart';

/// A rough guess at what a bill was for, from the words in its name.
enum Kind {
  home('Rent and bills', [
    'rent', 'electric', 'bijli', 'light', 'power', 'wi-fi', 'wifi', 'internet', 'broadband',
    'gas', 'cylinder', 'water', 'deposit', 'maintenance', 'society', 'dth', 'recharge', 'ac service',
  ]),
  help('House help', [
    'maid', 'cook', 'cleaner', 'cleaning', 'laundry', 'dhobi', 'press', 'plumber', 'electrician',
    'carpenter', 'pest', 'bai', 'didi', 'driver',
  ]),
  out('Eating out', [
    'biryani', 'pizza', 'momo', 'swiggy', 'zomato', 'dinner', 'lunch', 'breakfast', 'brunch', 'cafe',
    'coffee', 'chai', 'burger', 'dosa', 'beer', 'bar', 'restaurant', 'party', 'ice cream', 'boba',
    'kebab', 'rolls', 'thali', 'chinese', 'maggi', 'snack', 'cake',
  ]),
  food('Groceries', [
    'blinkit', 'zepto', 'instamart', 'bigbasket', 'big basket', 'dmart', 'grocer', 'kirana', 'sabzi',
    'vegetable', 'fruit', 'milk', 'doodh', 'eggs', 'bread', 'atta', 'rice', 'dal', 'ration',
    'supermarket', 'shopping', 'oil',
  ]),
  other('Everything else', []);

  const Kind(this.label, this.words);
  final String label;
  final List<String> words;

  static Kind of(String title) {
    final text = title.toLowerCase();
    // "Electrician" must not be read as "electric", so the longest word wins.
    Kind best = other;
    var length = 0;
    for (final k in values) {
      for (final w in k.words) {
        if (w.length > length && RegExp('(?<![a-z])${RegExp.escape(w)}').hasMatch(text)) {
          best = k;
          length = w.length;
        }
      }
    }
    return best;
  }
}

class Tally {
  const Tally(this.id, this.total, [this.count = 0]);

  /// A flatmate's id, or a name for [MonthReport.regulars].
  final String id;
  final int total;
  final int count;
}

class MonthReport {
  MonthReport._({
    required this.month,
    required this.bills,
    required this.total,
    required this.before,
    required this.kinds,
    required this.paid,
    required this.shares,
    required this.regulars,
    required this.chores,
    required this.over,
  });

  /// The first of the month.
  final DateTime month;
  final List<Bill> bills;
  final int total;

  /// What the month before came to, or null if it had no bills.
  final int? before;
  final List<(Kind, int)> kinds;

  /// Who put the money down, most first.
  final List<Tally> paid;

  /// Whose money it really was, most first.
  final List<Tally> shares;

  /// Names that came up more than once.
  final List<Tally> regulars;

  /// Points and how many chores, most points first. Only people who did any.
  final List<Tally> chores;

  /// Whether the month has finished.
  final bool over;

  bool get isEmpty => bills.isEmpty && chores.isEmpty;

  /// Everyone level on the top score, so a tie is shared.
  List<String> get champions => [
    for (final c in chores)
      if (c.total == chores.first.total) c.id,
  ];

  Bill? get biggest => bills.isEmpty
      ? null
      : bills.reduce((a, b) => b.amount > a.amount ? b : a);

  static bool _in(DateTime d, DateTime month) =>
      d.year == month.year && d.month == month.month;

  factory MonthReport.of(FlatData data, DateTime any, {required DateTime now}) {
    final month = DateTime(any.year, any.month);
    final last = DateTime(any.year, any.month - 1);
    final bills = [for (final b in data.bills) if (_in(b.on, month)) b];
    final old = data.bills.where((b) => _in(b.on, last)).toList();

    final kinds = <Kind, int>{};
    final paid = <String, int>{};
    final shares = <String, int>{};
    final names = <String, (String, int, int)>{};
    for (final b in bills) {
      kinds.update(Kind.of(b.title), (v) => v + b.amount, ifAbsent: () => b.amount);
      paid.update(b.paidBy, (v) => v + b.amount, ifAbsent: () => b.amount);
      for (final s in b.shares.entries) {
        if (s.value == 0) continue;
        shares.update(s.key, (v) => v + s.value, ifAbsent: () => s.value);
      }
      final key = b.title.toLowerCase().trim();
      final seen = names[key];
      names[key] = (seen?.$1 ?? b.title, (seen?.$2 ?? 0) + b.amount, (seen?.$3 ?? 0) + 1);
    }
    final points = <String, int>{}, times = <String, int>{};
    for (final e in data.effort.where((e) => _in(e.at, month))) {
      points.update(e.by, (v) => v + e.points, ifAbsent: () => e.points);
      times.update(e.by, (v) => v + 1, ifAbsent: () => 1);
    }
    List<Tally> ranked(Map<String, int> m, [Map<String, int> count = const {}]) =>
        [for (final e in m.entries) Tally(e.key, e.value, count[e.key] ?? 0)]
          ..sort((a, b) => b.total.compareTo(a.total));
    return MonthReport._(
      month: month,
      bills: bills,
      total: bills.fold(0, (a, b) => a + b.amount),
      before: old.isEmpty ? null : old.fold<int>(0, (a, b) => a + b.amount),
      kinds: [for (final e in kinds.entries) (e.key, e.value)]
        ..sort((a, b) => b.$2.compareTo(a.$2)),
      paid: ranked(paid),
      shares: ranked(shares),
      regulars: [
        for (final n in names.values)
          if (n.$3 > 1) Tally(n.$1, n.$2, n.$3),
      ]..sort((a, b) => b.count != a.count ? b.count.compareTo(a.count) : b.total.compareTo(a.total)),
      chores: ranked(points, times),
      over: !now.isBefore(DateTime(any.year, any.month + 1)),
    );
  }

  /// Months with anything in them, newest first.
  static List<DateTime> months(FlatData data) {
    final seen = {
      for (final b in data.bills) DateTime(b.on.year, b.on.month),
    }.toList()..sort((a, b) => b.compareTo(a));
    return seen;
  }
}

/// `2026-12`
String monthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';
