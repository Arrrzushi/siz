/// Bills that come round again: rent, Wi-Fi, the maid.
library;

import 'chore_rota.dart' show addDays, dayOf;
import 'quick_add.dart' show Every;

/// The date after [from]. Monthly bills keep to [day], so rent on the 31st
/// lands on the 30th or 28th when it must and then goes back to the 31st.
DateTime nextRound(DateTime from, Every every, {required int day}) {
  if (every == Every.week) return addDays(dayOf(from), 7);
  final month = DateTime.utc(from.year, from.month + 1);
  return DateTime.utc(month.year, month.month, _fit(month, day));
}

int _fit(DateTime month, int day) {
  final last = DateTime.utc(month.year, month.month + 1, 0).day;
  return day > last ? last : day;
}

/// Every date that has come round by [now], oldest first. Somebody who does
/// not open the app for a season should not get a year of rent at once, so at
/// most [most] are returned; the rest are skipped.
List<DateTime> roundsDue(
  DateTime next,
  Every every, {
  required int day,
  required DateTime now,
  int most = 6,
}) {
  final due = <DateTime>[];
  final today = dayOf(now);
  for (var d = dayOf(next); !d.isAfter(today); d = nextRound(d, every, day: day)) {
    due.add(d);
  }
  return due.length > most ? due.sublist(due.length - most) : due;
}

/// The first date after [now].
DateTime roundAfter(
  DateTime next,
  Every every, {
  required int day,
  required DateTime now,
}) {
  var d = dayOf(next);
  while (!d.isAfter(dayOf(now))) {
    d = nextRound(d, every, day: day);
  }
  return d;
}
