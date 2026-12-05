import '../core/dates.dart';

// Times and durations in words, the web app's helpers (js/app.js): a 24-hour clock everywhere (08:30), in English and Chinese.
String _two(int n) => n.toString().padLeft(2, '0');

/// Hours of the day (8.5) as a clock time (08:30).
String clockH(double h) {
  h = ((h % 24) + 24) % 24;
  var hh = h.floor(), mm = ((h - hh) * 60).round();
  if (mm == 60) {
    mm = 0;
    hh = (hh + 1) % 24;
  }
  return '${_two(hh)}:${_two(mm)}';
}

String clockMs(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return clockH(d.hour + d.minute / 60);
}

/// Seconds as h:mm:ss (9:59:54).
String hms(int sec) {
  if (sec < 0) sec = 0;
  return '${sec ~/ 3600}:${_two(sec % 3600 ~/ 60)}:${_two(sec % 60)}';
}

/// Minutes as "1 h 20 m", leaving out a zero part ("16 h", "45 m").
String hmTxt(int m, bool zh) {
  final a = m ~/ 60, b = m % 60, o = <String>[];
  if (a > 0 || b == 0) o.add('$a${zh ? ' 小时' : ' h'}');
  if (b > 0) o.add('$b${zh ? ' 分' : ' m'}');
  return o.join(' ');
}

String durTxt(double hrs, bool zh) => hmTxt((hrs * 60).round().clamp(0, 1 << 30), zh);

String overTxt(double h, bool zh) {
  final m = (h * 60).round().clamp(0, 1 << 30);
  return zh ? '超出目标 ${hmTxt(m, zh)}' : '${hmTxt(m, zh)} past your goal';
}

const _wdEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _moEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _wdZh = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

/// "Thu, Nov 26" / "11月26日周四", like Intl's short weekday, month and day.
String dateLbl(int ms, bool zh) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return zh ? '${d.month}月${d.day}日${_wdZh[d.weekday - 1]}' : '${_wdEn[d.weekday - 1]}, ${_moEn[d.month - 1]} ${d.day}';
}

/// A moment near now in day words, the way people say it: "tonight 21:43", "tomorrow 21:43", "today 14:00",
/// "last night 21:43"; further off it is the weekday ("Thu 21:43"). Chinese: 今晚 21:43, 明晚 21:43, 今天 14:00.
String nearTxt(int ms, int now, bool zh, {bool cap = false}) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms), k = dayKey(ms), t = dayKey(now), eve = d.hour >= 18;
  final String day;
  if (k == t) {
    day = zh ? (eve ? '今晚' : '今天') : (eve ? 'tonight' : 'today');
  } else if (k == addDays(t, 1)) {
    day = zh ? (eve ? '明晚' : '明天') : 'tomorrow';
  } else if (k == addDays(t, -1)) {
    day = zh ? (eve ? '昨晚' : '昨天') : (eve ? 'last night' : 'yesterday');
  } else {
    day = (zh ? _wdZh : _wdEn)[d.weekday - 1];
  }
  return '${cap && !zh ? day[0].toUpperCase() + day.substring(1) : day} ${clockMs(ms)}';
}
