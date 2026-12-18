/// Turning "who paid for what" into the fewest payments that clear it.
library;

class Transfer {
  const Transfer(this.from, this.to, this.amount);
  final String from;
  final String to;
  final int amount;

  @override
  bool operator ==(Object other) =>
      other is Transfer &&
      other.from == from &&
      other.to == to &&
      other.amount == amount;
  @override
  int get hashCode => Object.hash(from, to, amount);
  @override
  String toString() => '$from pays $to $amount';
}

/// Up to this many people with a balance, the answer is provably the smallest
/// number of payments. Above it the greedy answer is used, which is never
/// worse than one payment fewer than the number of people.
const int exactLimit = 12;

/// [balances]: positive is owed money, negative owes money. Must sum to zero.
///
/// A group of k people whose balances cancel out can always be cleared with
/// k - 1 payments, so the fewest payments comes from cutting the flat into as
/// many zero-sum groups as possible. That is a small dynamic programme over
/// subsets: for 8 people, 256 states.
List<Transfer> settleUp(Map<String, int> balances) {
  final people = balances.keys.where((k) => balances[k] != 0).toList()..sort();
  final total = people.fold<int>(0, (a, p) => a + balances[p]!);
  if (total != 0) {
    throw ArgumentError.value(total, 'balances', 'must add up to zero');
  }
  if (people.isEmpty) return const [];
  if (people.length > exactLimit) return _greedy(people, balances);
  return [
    for (final group in _zeroSumGroups(people, balances))
      ..._greedy(group, balances),
  ];
}

List<List<String>> _zeroSumGroups(List<String> people, Map<String, int> bal) {
  final n = people.length;
  final size = 1 << n;
  final sum = List<int>.filled(size, 0);
  // best[mask]: most zero-sum groups found while adding the people of `mask`
  // one at a time. A group closes each time the running sum returns to zero.
  final best = List<int>.filled(size, 0);
  final last = List<int>.filled(size, -1);
  for (var mask = 1; mask < size; mask++) {
    final low = _lowestBit(mask);
    sum[mask] = sum[mask & (mask - 1)] + bal[people[low]]!;
    var top = -1;
    for (var i = 0; i < n; i++) {
      if (mask & (1 << i) == 0) continue;
      final before = best[mask ^ (1 << i)];
      if (before > top) {
        top = before;
        last[mask] = i;
      }
    }
    best[mask] = top + (sum[mask] == 0 ? 1 : 0);
  }
  final groups = <List<String>>[];
  var group = <String>[];
  var mask = size - 1;
  while (mask != 0) {
    if (sum[mask] == 0 && group.isNotEmpty) {
      groups.add(group);
      group = <String>[];
    }
    final i = last[mask];
    group.add(people[i]);
    mask ^= 1 << i;
  }
  if (group.isNotEmpty) groups.add(group);
  return groups;
}

int _lowestBit(int mask) {
  var i = 0;
  while (mask & (1 << i) == 0) {
    i++;
  }
  return i;
}

/// Largest debtor pays largest creditor until nobody is left. Each payment
/// clears at least one person, so it takes at most `people - 1` payments.
List<Transfer> _greedy(List<String> people, Map<String, int> balances) {
  final left = {for (final p in people) p: balances[p]!};
  final result = <Transfer>[];
  while (true) {
    String? debtor;
    String? creditor;
    for (final p in people) {
      final v = left[p]!;
      if (v < 0 && (debtor == null || v < left[debtor]!)) debtor = p;
      if (v > 0 && (creditor == null || v > left[creditor]!)) creditor = p;
    }
    if (debtor == null || creditor == null) return result;
    final owed = -left[debtor]!;
    final due = left[creditor]!;
    final amount = owed < due ? owed : due;
    result.add(Transfer(debtor, creditor, amount));
    left[debtor] = left[debtor]! + amount;
    left[creditor] = due - amount;
  }
}
