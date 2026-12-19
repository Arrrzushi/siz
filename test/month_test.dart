import 'package:flutter_test/flutter_test.dart';
import 'package:siz/data/sample_flat.dart';
import 'package:siz/engine/month.dart';
import 'package:siz/models/models.dart';

void main() {
  final now = DateTime(2026, 12, 18, 20);

  test('guesses what a bill was for from its name', () {
    expect(Kind.of('Electricity'), Kind.home);
    expect(Kind.of('Electrician'), Kind.help);
    expect(Kind.of('Wi-Fi'), Kind.home);
    expect(Kind.of('Blinkit'), Kind.food);
    expect(Kind.of('Biryani night'), Kind.out);
    // "Barbell" is not a bar, and "Trent" is not rent.
    expect(Kind.of('Trent Bridge tickets'), Kind.other);
    expect(Kind.of('Fairy lights'), isNotNull);
  });

  test('every way of cutting the month comes to the same total', () {
    final data = sampleFlat(now);
    for (final month in MonthReport.months(data)) {
      final r = MonthReport.of(data, month, now: now);
      int sum(Iterable<int> all) => all.fold(0, (a, b) => a + b);
      expect(r.total, sum([for (final b in r.bills) b.amount]));
      expect(sum([for (final (_, v) in r.kinds) v]), r.total, reason: 'kinds');
      expect(sum([for (final t in r.paid) t.total]), r.total, reason: 'paid');
      expect(sum([for (final t in r.shares) t.total]), r.total, reason: 'shares');
    }
  });

  test('last month is finished and this one is not', () {
    final data = sampleFlat(now);
    final nov = MonthReport.of(data, DateTime(2026, 11, 9), now: now);
    final dec = MonthReport.of(data, now, now: now);
    expect(nov.month, DateTime(2026, 11));
    expect(nov.over, isTrue);
    expect(dec.over, isFalse);
    expect(dec.before, nov.total);
    expect(nov.before, isNull);
    expect(nov.biggest?.title, 'Rent');
    expect(nov.regulars.first.id, 'Blinkit');
    expect(nov.regulars.first.count, 3);
    expect(nov.champions, ['kabir']);
  });

  test('a tie at the top is shared, and nobody is left out of nothing', () {
    final base = sampleFlat(now);
    Effort e(String id, String by) =>
        Effort(id: id, choreId: 'c1', by: by, points: 3, at: DateTime(2026, 10, 4));
    final tied = FlatData(flat: base.flat, effort: [e('1', 'meera'), e('2', 'rohan')]);
    final r = MonthReport.of(tied, DateTime(2026, 10), now: now);
    expect(r.champions, unorderedEquals(['meera', 'rohan']));
    expect(r.total, 0);
    expect(r.biggest, isNull);
    expect(MonthReport.of(tied, DateTime(2026, 9), now: now).isEmpty, isTrue);
  });
}
