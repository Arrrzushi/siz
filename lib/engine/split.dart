/// Splitting one bill between people so the shares always add up to the total.
library;

enum SplitMode {
  equal('Equal'),
  exact('Exact'),
  percent('Percent'),
  shares('Shares');

  const SplitMode(this.label);
  final String label;

  static SplitMode fromName(String? name) =>
      values.firstWhere((m) => m.name == name, orElse: () => equal);
}

class SplitException implements Exception {
  const SplitException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// 100 percent in basis points. Percentages are whole basis points, so 33.33%
/// is 3333 and there is no floating point anywhere in a split.
const int fullPercent = 10000;

/// Divides [total] in proportion to [weights].
///
/// Everyone first gets the rounded-down share. The few units left over go to
/// the people whose shares were cut the most. When several people were cut by
/// the same amount (an equal split, usually) [turn] decides who is first in
/// line, so the same person does not pay the odd paisa on every bill.
List<int> divideByWeight(int total, List<int> weights, {int turn = 0}) {
  if (total < 0) throw const SplitException('The amount cannot be negative.');
  if (weights.isEmpty) {
    throw const SplitException('Pick at least one person.');
  }
  if (weights.any((w) => w < 0)) {
    throw const SplitException('A share cannot be negative.');
  }
  final sum = weights.fold<int>(0, (a, b) => a + b);
  if (sum == 0) throw const SplitException('At least one share is needed.');

  final n = weights.length;
  final big = BigInt.from(total);
  final bigSum = BigInt.from(sum);
  final result = List<int>.filled(n, 0);
  final cut = List<BigInt>.filled(n, BigInt.zero);
  for (var i = 0; i < n; i++) {
    final product = big * BigInt.from(weights[i]);
    result[i] = (product ~/ bigSum).toInt();
    cut[i] = product % bigSum;
  }
  final left = total - result.fold<int>(0, (a, b) => a + b);

  int place(int i) => (i - turn) % n;
  final order = List<int>.generate(n, (i) => i)
    ..sort((a, b) {
      final byCut = cut[b].compareTo(cut[a]);
      return byCut != 0 ? byCut : place(a).compareTo(place(b));
    });
  for (var k = 0; k < left; k++) {
    result[order[k]] += 1;
  }
  return result;
}

/// Returns what each person owes, in the order of [people].
///
/// [values] is ignored for an equal split, minor units for an exact split,
/// basis points for a percent split and whole shares for a share split.
Map<String, int> splitBill({
  required int total,
  required SplitMode mode,
  required List<String> people,
  Map<String, int> values = const {},
  int turn = 0,
}) {
  if (total <= 0) throw const SplitException('Enter an amount above zero.');
  if (people.isEmpty) throw const SplitException('Pick at least one person.');
  if (people.toSet().length != people.length) {
    throw const SplitException('Someone is listed twice.');
  }
  final given = [for (final p in people) values[p] ?? 0];
  final List<int> result;
  switch (mode) {
    case SplitMode.equal:
      result = divideByWeight(total, List.filled(people.length, 1), turn: turn);
    case SplitMode.exact:
      if (given.any((v) => v < 0)) {
        throw const SplitException('An amount cannot be negative.');
      }
      if (given.fold<int>(0, (a, b) => a + b) != total) {
        throw const SplitException('The amounts do not add up to the total.');
      }
      result = given;
    case SplitMode.percent:
      if (given.fold<int>(0, (a, b) => a + b) != fullPercent) {
        throw const SplitException('The percentages do not add up to 100.');
      }
      result = divideByWeight(total, given, turn: turn);
    case SplitMode.shares:
      result = divideByWeight(total, given, turn: turn);
  }
  return {for (var i = 0; i < people.length; i++) people[i]: result[i]};
}

/// A small stable number from an id, used as the [divideByWeight] turn.
int turnFromId(String id) {
  var hash = 0;
  for (final unit in id.codeUnits) {
    hash = (hash * 31 + unit) & 0x3fffffff;
  }
  return hash;
}
