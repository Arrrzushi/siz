import 'package:flutter_test/flutter_test.dart';
import 'package:siz/engine/code39.dart';
import 'package:siz/engine/quick_add.dart';
import 'package:siz/engine/repeats.dart';

void main() {
  DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

  test('rent on the 31st finds its way back to the 31st', () {
    var at = d(2027, 1, 31);
    final seen = <int>[];
    for (var i = 0; i < 4; i++) {
      at = nextRound(at, Every.month, day: 31);
      seen.add(at.day);
    }
    expect(seen, [28, 31, 30, 31]);
  });

  test('December rolls into January', () {
    expect(nextRound(d(2026, 12, 1), Every.month, day: 1), d(2027, 1, 1));
    expect(nextRound(d(2026, 12, 28), Every.week, day: 28), d(2027, 1, 4));
  });

  test('missed months come up, but not a year of them', () {
    expect(
      roundsDue(d(2026, 10, 5), Every.month, day: 5, now: DateTime(2026, 12, 18)),
      [d(2026, 10, 5), d(2026, 11, 5), d(2026, 12, 5)],
    );
    expect(
      roundsDue(d(2025, 1, 5), Every.month, day: 5, now: DateTime(2026, 12, 18)).length,
      6,
    );
    expect(roundsDue(d(2026, 12, 19), Every.month, day: 19, now: DateTime(2026, 12, 18)), isEmpty);
  });

  test('the next one is always ahead', () {
    expect(
      roundAfter(d(2025, 1, 31), Every.month, day: 31, now: DateTime(2026, 12, 18)),
      d(2026, 12, 31),
    );
  });

  test('Code 39 starts and ends with a star and keeps its widths', () {
    final bars = code39('SIZ 2026-12');
    // Thirteen characters of nine elements, and a gap between each pair.
    expect(bars.length, 13 * 9 + 12);
    expect(bars.take(9), code39('').take(9));
    expect(bars.every((w) => w == 1 || w == 3), isTrue);
    expect(() => code39('é'), throwsArgumentError);
  });
}
