/// Whose turn is it? Chores rotate by effort, not by headcount: whoever has
/// done the least work lately is next.
library;

/// How far back effort counts. Older work is forgiven and forgotten.
const int effortWindowDays = 56;

/// A day with no clock attached, safe from daylight-saving jumps.
DateTime dayOf(DateTime t) => DateTime.utc(t.year, t.month, t.day);

DateTime addDays(DateTime day, int days) =>
    DateTime.utc(day.year, day.month, day.day + days);

int daysBetween(DateTime from, DateTime to) =>
    dayOf(to).difference(dayOf(from)).inDays;

class EffortEntry {
  const EffortEntry({
    required this.choreId,
    required this.by,
    required this.points,
    required this.at,
  });
  final String choreId;
  final String by;
  final int points;
  final DateTime at;
}

/// Points per person inside the window. People who joined part-way start
/// level with the flat's lowest scorer at that moment through [headStart], so
/// nobody new is handed every chore at once.
Map<String, int> effortByPerson(
  Iterable<String> people,
  Iterable<EffortEntry> log, {
  required DateTime now,
  Map<String, int> headStart = const {},
}) {
  final from = addDays(dayOf(now), -effortWindowDays);
  final result = {for (final p in people) p: headStart[p] ?? 0};
  for (final e in log) {
    if (result.containsKey(e.by) && !dayOf(e.at).isBefore(from)) {
      result[e.by] = result[e.by]! + e.points;
    }
  }
  return result;
}

/// Picks who does a chore next.
///
/// 1. The lowest effort total goes first.
/// 2. If tied, whoever did this particular chore longest ago (or never).
/// 3. If still tied, the order of the rota.
String nextTurn({
  required List<String> rota,
  required Map<String, int> effort,
  required Map<String, DateTime> lastDone,
}) {
  if (rota.isEmpty) throw ArgumentError.value(rota, 'rota', 'is empty');
  var best = rota.first;
  for (final p in rota.skip(1)) {
    final a = effort[p] ?? 0;
    final b = effort[best] ?? 0;
    if (a < b) {
      best = p;
    } else if (a == b) {
      final pl = lastDone[p];
      final bl = lastDone[best];
      if (bl != null && (pl == null || pl.isBefore(bl))) best = p;
    }
  }
  return best;
}

/// The next [count] turns if everything gets done, used for the preview.
List<String> previewTurns({
  required List<String> rota,
  required Map<String, int> effort,
  required Map<String, DateTime> lastDone,
  required int points,
  required int count,
  required DateTime from,
}) {
  final e = {for (final p in rota) p: effort[p] ?? 0};
  final l = Map<String, DateTime>.of(lastDone);
  final result = <String>[];
  for (var i = 0; i < count; i++) {
    final who = nextTurn(rota: rota, effort: e, lastDone: l);
    result.add(who);
    e[who] = e[who]! + points;
    l[who] = addDays(dayOf(from), i);
  }
  return result;
}

/// When a finished chore comes round again. Done on time, it keeps its day of
/// the week. Done late, the gap is counted from the day it was really done.
DateTime nextDue({
  required DateTime due,
  required DateTime doneOn,
  required int everyDays,
}) {
  final d = dayOf(due);
  final done = dayOf(doneOn);
  return addDays(done.isAfter(d) ? done : d, everyDays);
}

/// A finished chore stays flipped until its day is over.
bool shouldTurnOver({
  required DateTime due,
  required DateTime doneOn,
  required DateTime now,
}) {
  final d = dayOf(due);
  final done = dayOf(doneOn);
  return dayOf(now).isAfter(done.isAfter(d) ? done : d);
}
