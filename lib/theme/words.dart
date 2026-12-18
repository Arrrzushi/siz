import '../engine/chore_rota.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _longMonths = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String tillDate(DateTime d) => '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

String shortDate(DateTime d, DateTime now) =>
    '${d.day} ${_months[d.month - 1]}${d.year == now.year ? '' : ' ${d.year}'}';

String monthTitle(DateTime d, DateTime now) =>
    '${_longMonths[d.month - 1]}${d.year == now.year ? '' : ' ${d.year}'}';

/// "today", "tomorrow", "Friday", "2 days late".
String dueWords(DateTime due, DateTime now) {
  final n = daysBetween(now, due);
  if (n == 0) return 'today';
  if (n == 1) return 'tomorrow';
  if (n == -1) return '1 day late';
  if (n < 0) return '${-n} days late';
  if (n < 7) {
    return const [
      'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
    ][due.weekday - 1];
  }
  return shortDate(due, now);
}

String everyWords(int days) => switch (days) {
  0 => 'just once',
  1 => 'every day',
  7 => 'every week',
  14 => 'every two weeks',
  30 => 'every 30 days',
  _ => 'every $days days',
};

String plural(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : many ?? '${one}s'}';

/// "Kabir", "Kabir and Meera", "Kabir, Meera and 2 more".
String listNames(List<String> names, {int show = 3}) {
  if (names.isEmpty) return 'nobody';
  if (names.length == 1) return names.first;
  if (names.length > show) {
    return '${names.take(show - 1).join(', ')} and ${names.length - show + 1} more';
  }
  return '${names.take(names.length - 1).join(', ')} and ${names.last}';
}
