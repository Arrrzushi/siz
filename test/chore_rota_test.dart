import 'package:flutter_test/flutter_test.dart';
import 'package:siz/engine/chore_rota.dart';

void main() {
  final today = DateTime(2026, 12, 18, 21, 30);
  EffortEntry did(String who, int points, int daysAgo, [String chore = 'x']) =>
      EffortEntry(
        choreId: chore,
        by: who,
        points: points,
        at: today.subtract(Duration(days: daysAgo)),
      );

  test('the lightest load goes next', () {
    expect(
      nextTurn(rota: ['a', 'b'], effort: {'a': 5, 'b': 3}, lastDone: {}),
      'b',
    );
  });

  test('a tie goes to whoever did this chore longest ago, then rota order', () {
    final e = {'a': 4, 'b': 4, 'c': 4};
    expect(
      nextTurn(
        rota: ['a', 'b', 'c'],
        effort: e,
        lastDone: {'a': DateTime(2026, 12, 10), 'b': DateTime(2026, 12, 1), 'c': DateTime(2026, 12, 9)},
      ),
      'b',
    );
    expect(
      nextTurn(
        rota: ['a', 'b', 'c'],
        effort: e,
        lastDone: {'a': DateTime(2026, 12, 10), 'b': DateTime(2026, 12, 1)},
      ),
      'c',
    );
    expect(nextTurn(rota: ['a', 'b'], effort: e, lastDone: {}), 'a');
  });

  test('a heavy chore buys a rest from light ones', () {
    // a just scrubbed the bathroom (5). The next five one-point jobs are b's.
    final turns = previewTurns(
      rota: ['a', 'b'],
      effort: {'a': 5, 'b': 0},
      lastDone: {},
      points: 1,
      count: 5,
      from: today,
    );
    expect(turns, everyElement('b'));
  });

  test('over time nobody is more than one chore ahead', () {
    final effort = {'a': 0, 'b': 0, 'c': 0, 'd': 0};
    final last = <String, DateTime>{};
    const sizes = [1, 3, 2, 5, 1, 4, 2];
    for (var i = 0; i < 700; i++) {
      final who = nextTurn(
        rota: effort.keys.toList(),
        effort: effort,
        lastDone: last,
      );
      effort[who] = effort[who]! + sizes[i % sizes.length];
      last[who] = addDays(dayOf(today), i);
      final v = effort.values.toList()..sort();
      expect(v.last - v.first, lessThanOrEqualTo(5));
    }
  });

  test('old effort is forgotten and newcomers start level', () {
    final e = effortByPerson(
      ['a', 'b'],
      [did('a', 5, 200), did('a', 2, 3), did('gone', 9, 1)],
      now: today,
      headStart: {'b': 2},
    );
    expect(e, {'a': 2, 'b': 2});
  });

  test('done on time keeps its weekday, done late counts from the real day', () {
    final due = DateTime(2026, 12, 14);
    expect(
      nextDue(due: due, doneOn: DateTime(2026, 12, 13, 23), everyDays: 7),
      DateTime.utc(2026, 12, 21),
    );
    expect(
      nextDue(due: due, doneOn: DateTime(2026, 12, 17, 1), everyDays: 7),
      DateTime.utc(2026, 12, 24),
    );
  });

  test('a magnet stays flipped until the day is over', () {
    final due = DateTime(2026, 12, 18);
    bool over(DateTime done, DateTime now) =>
        shouldTurnOver(due: due, doneOn: done, now: now);
    expect(over(today, DateTime(2026, 12, 18, 23, 59)), isFalse);
    expect(over(today, DateTime(2026, 12, 19, 0, 1)), isTrue);
    // Done two days early: it waits for its own day to pass.
    expect(over(DateTime(2026, 12, 16), DateTime(2026, 12, 18, 9)), isFalse);
  });
}
