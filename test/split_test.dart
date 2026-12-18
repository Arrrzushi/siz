import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:siz/engine/split.dart';

void main() {
  const people = ['a', 'b', 'c'];

  test('an equal split hands out the odd paise one each', () {
    final s = splitBill(total: 10000, mode: SplitMode.equal, people: people);
    expect(s.values, [3334, 3333, 3333]);
  });

  test('the odd paisa moves to a different person from bill to bill', () {
    int lucky(int turn) => splitBill(
      total: 10000,
      mode: SplitMode.equal,
      people: people,
      turn: turn,
    ).values.toList().indexOf(3334);
    expect({lucky(0), lucky(1), lucky(2)}, {0, 1, 2});
  });

  test('a percent split rounds the person who lost most', () {
    final s = splitBill(
      total: 101,
      mode: SplitMode.percent,
      people: people,
      values: {'a': 5000, 'b': 2500, 'c': 2500},
    );
    // 50.5, 25.25, 25.25: the odd paisa belongs to a.
    expect(s, {'a': 51, 'b': 25, 'c': 25});
  });

  test('shares are in proportion', () {
    final s = splitBill(
      total: 90000,
      mode: SplitMode.shares,
      people: people,
      values: {'a': 1, 'b': 2, 'c': 0},
    );
    expect(s, {'a': 30000, 'b': 60000, 'c': 0});
  });

  test('exact amounts must match the total', () {
    Map<String, int> go(int c) => splitBill(
      total: 1000,
      mode: SplitMode.exact,
      people: people,
      values: {'a': 500, 'b': 300, 'c': c},
    );
    expect(go(200)['c'], 200);
    expect(() => go(199), throwsA(isA<SplitException>()));
  });

  test('bad input is refused with a reason', () {
    Matcher refused = throwsA(isA<SplitException>());
    expect(
      () => splitBill(total: 0, mode: SplitMode.equal, people: people),
      refused,
    );
    expect(
      () => splitBill(total: 5, mode: SplitMode.equal, people: []),
      refused,
    );
    expect(
      () => splitBill(total: 5, mode: SplitMode.equal, people: ['a', 'a']),
      refused,
    );
    expect(
      () => splitBill(
        total: 5,
        mode: SplitMode.percent,
        people: people,
        values: {'a': 9999},
      ),
      refused,
    );
    expect(() => divideByWeight(5, [0, 0]), refused);
  });

  test('shares always add up and never stray more than one unit', () {
    final r = Random(7);
    for (var i = 0; i < 5000; i++) {
      final n = 1 + r.nextInt(8);
      final total = r.nextInt(1 << 31) + 1;
      final weights = [for (var k = 0; k < n; k++) r.nextInt(10000)];
      if (weights.every((w) => w == 0)) weights[0] = 1;
      final sum = weights.reduce((a, b) => a + b);
      final out = divideByWeight(total, weights, turn: r.nextInt(1000));
      expect(out.reduce((a, b) => a + b), total);
      for (var k = 0; k < n; k++) {
        expect((out[k] - total * weights[k] / sum).abs(), lessThan(1.0001));
      }
    }
  });
}
