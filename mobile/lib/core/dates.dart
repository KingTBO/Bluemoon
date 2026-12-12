// Local calendar dates as 'YYYY-MM-DD' keys, exactly as js/core.js has them (section "dates").
// Every rule that talks about "a day" uses the phone's own time zone, the same as the web app.

const int H = 3600000;
const int D = 86400000;

String _pad(int n) => n < 10 ? '0$n' : '$n';

DateTime _local(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);

/// The local date of a moment.
String dayKey(int ms) {
  final d = _local(ms);
  return '${d.year}-${_pad(d.month)}-${_pad(d.day)}';
}

/// Local midnight at the start of a date key.
DateTime keyToDate(String k) {
  final p = k.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

int keyToMs(String k) => keyToDate(k).millisecondsSinceEpoch;

String addDays(String k, num n) {
  final d = keyToDate(k);
  return dayKey(DateTime(d.year, d.month, d.day + n.toInt()).millisecondsSinceEpoch);
}

/// The Monday of the week a moment falls in (weeks start on Monday, like the calendar).
String mondayOf(int ms) {
  final d = _local(ms);
  final m = DateTime(d.year, d.month, d.day - (d.weekday - 1));
  return dayKey(m.millisecondsSinceEpoch);
}

/// String order of keys is date order, as in JavaScript.
bool keyLE(String a, String b) => a.compareTo(b) <= 0;
bool keyLT(String a, String b) => a.compareTo(b) < 0;
