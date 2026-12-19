/// Reads a bill out of one typed line, the way people write them in a chat:
///
///     Blinkit 1246 split 4, Meera paid
///     momos 600 with kabir yesterday
///     rent 48000 every month, not Rohan
///
/// It never guesses silently. Whatever it understood comes back as [marks], so
/// the screen can show it, and anything it could not settle is a [problem].
library;

import 'money.dart';

/// Someone who can be named in the line.
class Named {
  const Named(this.id, this.name);
  final String id;
  final String name;
}

enum MarkKind { amount, payer, people, day, every, note }

/// A stretch of the line that was understood.
class Mark {
  const Mark(this.kind, this.start, this.end, {this.person});
  final MarkKind kind;
  final int start;
  final int end;

  /// Who it names, for [MarkKind.payer].
  final String? person;
}

enum Every {
  week('Every week'),
  month('Every month');

  const Every(this.label);
  final String label;

  static Every? fromName(String? name) =>
      values.where((e) => e.name == name).firstOrNull;
}

class QuickBill {
  const QuickBill({
    required this.title,
    required this.amount,
    required this.payer,
    required this.people,
    required this.on,
    required this.marks,
    this.every,
    this.note = '',
    this.problem,
    this.saidPeople = false,
    this.saidPayer = false,
  });

  final String title;

  /// Minor units. Null until there is a number in the line.
  final int? amount;
  final String payer;

  /// Who shares it, in the flat's order.
  final List<String> people;
  final DateTime on;
  final Every? every;
  final String note;
  final List<Mark> marks;

  /// Something that has to be fixed before this can go up.
  final String? problem;

  /// Whether the line named people or a payer, or they are just the default.
  final bool saidPeople;
  final bool saidPayer;

  bool get ready => problem == null && amount != null && title.isNotEmpty;
}

const _weekdays = [
  'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday',
];
const _monthsShort = [
  'jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec',
];

QuickBill readQuickBill(
  String line, {
  required List<Named> people,
  required String me,
  required Currency currency,
  required DateTime now,
}) {
  final marks = <Mark>[];
  // Understood stretches are blanked out, so later steps see only what is left
  // while every position still lines up with what was typed.
  var rest = line;
  final lower = line.toLowerCase();
  String? problem;

  void take(MarkKind? kind, int from, int to, {String? person}) {
    if (kind != null) marks.add(Mark(kind, from, to, person: person));
    rest = rest.replaceRange(from, to, '\u0000' * (to - from));
  }

  RegExpMatch? find(String pattern) =>
      RegExp(pattern, caseSensitive: false, unicode: true).firstMatch(rest);

  // "quoted words" are the note in biro.
  var note = '';
  final quoted = RegExp('["\u201c]([^"\u201d]+)["\u201d]').firstMatch(rest);
  if (quoted != null) {
    note = quoted[1]!.trim();
    take(MarkKind.note, quoted.start, quoted.end);
  }

  // People ---------------------------------------------------------------

  final names = _nameTable(people, me);
  final word = names.keys.map(RegExp.escape).join('|');
  final one = '(?<![\\p{L}\\p{N}])(?:$word)(?![\\p{L}\\p{N}])';
  final some = '$one(?:(?:\\s*(?:,|&|\\+|and|aur)\\s*|\\s+)$one)*';
  List<String> who(String text) => [
    for (final m in RegExp(one, caseSensitive: false, unicode: true).allMatches(text))
      names[m[0]!.toLowerCase()]!,
  ];

  String? payer;
  for (final pattern in [
    '(?:paid\\s+by|by)\\s+($one)',
    '($one)\\s+(?:paid|pays|ne\\s+diya)',
    '(?:$one)\\s+(?:paid|pays)',
  ]) {
    final m = find(pattern);
    if (m == null) continue;
    payer = who(m[0]!).first;
    take(MarkKind.payer, m.start, m.end, person: payer);
    break;
  }
  final saidPayer = payer != null;
  payer ??= me;

  Set<String>? inIt;
  final except = find('(?:not|without|except|minus|but\\s+not)\\s+($some)');
  if (except != null) {
    final out = who(except[0]!).toSet();
    inIt = {for (final p in people) if (!out.contains(p.id)) p.id};
    take(MarkKind.people, except.start, except.end);
  }
  final only = find('(?:only\\s+for|just\\s+for|for|between)\\s+($some)(?:\\s+only)?');
  if (only != null) {
    inIt = who(only[0]!).toSet();
    take(MarkKind.people, only.start, only.end);
  }
  final company = find('(?:split\\s+)?with\\s+($some)');
  if (company != null) {
    inIt = {...who(company[0]!), me, if (saidPayer) payer};
    take(MarkKind.people, company.start, company.end);
  }

  final everyone = find(
    '(?:split\\s+)?(?:with\\s+|for\\s+|between\\s+)?(?:everyone|everybody|all\\s+of\\s+us|the\\s+flat)'
    '|split\\s+(?:equally|evenly|all)',
  );
  if (everyone != null) {
    inIt ??= {for (final p in people) p.id};
    take(MarkKind.people, everyone.start, everyone.end);
  }
  // "split 4", "4 ways", "/4". Only useful if it agrees with who is in it.
  final count = find(
    '(?:split|divide[d]?)\\s*(?:in|by|into|between)?\\s*(\\d{1,2})(?![\\d.,]*\\d)(?:\\s*ways?)?'
    '|(?<!\\d)(\\d{1,2})\\s*ways?\\b'
    '|/\\s*(\\d{1,2})(?!\\d)',
  );
  if (count != null) {
    final n = int.parse(count[1] ?? count[2] ?? count[3]!);
    final have = inIt?.length ?? people.length;
    if (n != have) {
      problem = inIt == null
          ? n > people.length
              ? 'Only ${people.length} of you live here, so it cannot split $n ways.'
              : 'Split $n ways between whom? Add "with" and their names.'
          : 'That names $have people, not $n.';
    }
    take(MarkKind.people, count.start, count.end);
  } else {
    final bare = find('\\bsplit\\b(?:\\s+it)?');
    if (bare != null) take(null, bare.start, bare.end);
  }

  // How often --------------------------------------------------------------

  Every? every;
  final often = find('\\b(?:every\\s+(month|week)|(month|week)ly)\\b');
  if (often != null) {
    every = (often[1] ?? often[2])!.toLowerCase() == 'week' ? Every.week : Every.month;
    take(MarkKind.every, often.start, often.end);
  }

  // Which day --------------------------------------------------------------

  var on = now;
  DateTime back(int days) => DateTime(now.year, now.month, now.day - days, 12);
  final near = find('\\b(?:on\\s+)?(today|yesterday|day\\s+before\\s+yesterday)\\b');
  final weekday = find('\\b(?:on|last)\\s+(${_weekdays.join('|')})\\b');
  final date = find('\\b(?:on\\s+)?(\\d{1,2})(?:st|nd|rd|th)?\\s+(${_monthsShort.join('|')})[a-z]*\\b');
  final m = near ?? weekday ?? date;
  if (m != null) {
    if (near != null) {
      final w = near[1]!.toLowerCase();
      on = w == 'today'
          ? now
          : w == 'yesterday'
          ? back(1)
          : back(2);
    } else if (weekday != null) {
      final want = _weekdays.indexOf(weekday[1]!.toLowerCase()) + 1;
      final gap = (now.weekday - want) % 7;
      on = back(gap == 0 ? 7 : gap);
    } else {
      final day = int.parse(date![1]!);
      final month = _monthsShort.indexOf(date[2]!.toLowerCase()) + 1;
      var d = DateTime(now.year, month, day, 12);
      if (d.month != month || day == 0) {
        problem ??= 'There is no ${date[0]!.replaceFirst(RegExp('^on '), '').trim()}.';
        d = now;
      } else if (d.isAfter(now)) {
        d = DateTime(now.year - 1, month, day, 12);
      }
      on = d;
    }
    take(MarkKind.day, m.start, m.end);
  }

  // How much ---------------------------------------------------------------

  // With a currency sign first, then the last number standing on its own:
  // people write "2 pizzas 890", not "890 2 pizzas".
  final sign = [currency.symbol, currency.receiptSymbol, if (currency == Currency.inr) ...['rs.', 'rs', 'inr']]
      .map((s) => RegExp.escape(s.trim()))
      .where((s) => s.isNotEmpty)
      .toSet()
      .join('|');
  const figure = r'\d[\d,]*(?:\.\d+)?|\.\d+';
  int? amount;
  final signed = find('(?:$sign)\\s*($figure)\\s*(k)?(?![\\p{L}\\p{N}])(?:\\s*/-)?');
  final plain = RegExp(
    '(?<![\\p{L}\\p{N}.,])($figure)\\s*(k)?(?![\\p{L}\\p{N}])(?:\\s*(?:/-|$sign|rupees|bucks)(?![\\p{L}\\p{N}]))?',
    caseSensitive: false,
    unicode: true,
  ).allMatches(rest).lastOrNull;
  final number = signed ?? plain;
  if (number != null) {
    final digits = number[1]!.replaceFirst(RegExp(r',+$'), '');
    amount = parseMoney(digits, currency);
    if (amount != null && number[2] != null) {
      final k = parseMoney(digits, currency)! * 1000;
      amount = k > maxWholeUnits * currency.unit ? null : k;
    }
    if (amount == null) {
      problem ??= 'That amount is not one SIZ can read. Try 1240.50.';
    } else if (amount == 0) {
      amount = null;
      problem ??= 'It has to be more than nothing.';
    }
    var end = number.end;
    while (end > number.start && rest[end - 1].trim().isEmpty) {
      end--;
    }
    take(MarkKind.amount, number.start, end);
  }

  // Whatever is left is the name ---------------------------------------------

  var title = rest
      .replaceAll(RegExp('\u0000+'), ' \u0000 ')
      .split('\u0000')
      .map((s) => s.trim().replaceAll(RegExp(r'^[\s,;:.\-]+|[\s,;:\-]+$'), ''))
      .where((s) => s.isNotEmpty)
      .join(' ')
      .replaceAll(RegExp(r'\s+'), ' ');
  title = title
      .replaceFirst(RegExp(r'^(?:for|and|the|on)\s+(?=\S)', caseSensitive: false), '')
      .replaceFirst(RegExp(r'\s+(?:for|and|on|by|with|not)$', caseSensitive: false), '')
      .trim();
  if (title.length > 40) title = title.substring(0, 40).trim();
  if (title.isNotEmpty) {
    title = title[0].toUpperCase() + title.substring(1);
  }

  final ordered = [
    for (final p in people)
      if (inIt == null || inIt.contains(p.id)) p.id,
  ];
  if (ordered.isEmpty) problem ??= 'That leaves nobody to share it.';

  return QuickBill(
    title: title,
    amount: amount,
    payer: payer,
    people: ordered,
    on: on,
    every: every,
    note: note.length > 60 ? note.substring(0, 60) : note,
    marks: marks..sort((a, b) => a.start.compareTo(b.start)),
    problem: lower.trim().isEmpty ? null : problem,
    saidPeople: inIt != null,
    saidPayer: saidPayer,
  );
}

/// Every way of writing someone's name that can only mean them: the whole
/// name, the first name, and shortenings of three letters or more.
Map<String, String> _nameTable(List<Named> people, String me) {
  final table = <String, String>{'i': me, 'me': me, 'myself': me};
  final clash = <String>{};
  void add(String word, String id) {
    final w = word.toLowerCase().trim();
    if (w.length < 2) return;
    if (table.containsKey(w) && table[w] != id) clash.add(w);
    table[w] = id;
  }

  for (final p in people) {
    final first = p.name.trim().split(RegExp(r'\s+')).first;
    add(p.name, p.id);
    add(first, p.id);
    for (var n = 3; n < first.length; n++) {
      add(first.substring(0, n), p.id);
    }
  }
  // Two people who could both be meant: only the longer name will do.
  for (final w in clash) {
    final exact = people.where(
      (p) => p.name.trim().toLowerCase() == w,
    ).toList();
    exact.length == 1 ? table[w] = exact.first.id : table.remove(w);
  }
  // Longest first, so "Rohan" is not read as "Roh" and leftovers.
  return Map.fromEntries(
    table.entries.toList()..sort((a, b) => b.key.length.compareTo(a.key.length)),
  );
}
