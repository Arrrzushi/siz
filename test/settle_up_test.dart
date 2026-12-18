import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:siz/engine/settle_up.dart';

Map<String, int> after(Map<String, int> balances, List<Transfer> plan) {
  final left = Map.of(balances);
  for (final t in plan) {
    expect(t.amount, greaterThan(0));
    expect(t.from, isNot(t.to));
    left[t.from] = left[t.from]! + t.amount;
    left[t.to] = left[t.to]! - t.amount;
  }
  return left;
}

/// Slow but obviously right: tries every way of clearing the first person.
int fewest(List<int> b) {
  final i = b.indexWhere((v) => v != 0);
  if (i < 0) return 0;
  var best = 1 << 30;
  for (var j = i + 1; j < b.length; j++) {
    if (b[j] == 0 || b[j].sign == b[i].sign) continue;
    final next = [...b];
    next[j] += next[i];
    next[i] = 0;
    best = min(best, 1 + fewest(next));
  }
  return best;
}

void main() {
  test('nothing to do when everyone is square', () {
    expect(settleUp({'a': 0, 'b': 0}), isEmpty);
    expect(settleUp({}), isEmpty);
  });

  test('finds separate pairs that a greedy pass would tangle', () {
    // Greedy pairs the 6 with the 5 first and ends up with four payments.
    final b = {'a': 600, 'b': -500, 'c': 500, 'd': -400, 'e': -200};
    final plan = settleUp(b);
    expect(plan.length, 3);
    expect(after(b, plan).values.every((v) => v == 0), isTrue);
  });

  test('refuses balances that do not cancel out', () {
    expect(() => settleUp({'a': 5}), throwsArgumentError);
  });

  test('matches brute force for flats of up to 8', () {
    final r = Random(42);
    for (var i = 0; i < 400; i++) {
      final n = 2 + r.nextInt(7);
      final b = {for (var k = 0; k < n; k++) 'p$k': (r.nextInt(13) - 6) * 100};
      final sum = b.values.reduce((x, y) => x + y);
      b['p0'] = b['p0']! - sum;
      final plan = settleUp(b);
      expect(after(b, plan).values.every((v) => v == 0), isTrue);
      expect(plan.length, fewest(b.values.toList()), reason: '$b');
    }
  });

  test('larger groups still clear in at most people - 1 payments', () {
    final r = Random(3);
    final b = {for (var k = 0; k < 30; k++) 'p$k': r.nextInt(99999) - 50000};
    b['p0'] = b['p0']! - b.values.reduce((x, y) => x + y);
    final plan = settleUp(b);
    expect(plan.length, lessThan(30));
    expect(after(b, plan).values.every((v) => v == 0), isTrue);
  });
}
