// 农历 (the Chinese lunisolar calendar) for 轻伴's Days calendar (Tengbo, 10 Dec 2026: "update the regular calendar here to
// 农历"; the season board already set the look: a small 农历 day under each date, 节气 and 节日 in red, all year in 轻伴).
// One number per lunar year 1999..2100 from a fixed table (made with the lunar_python library, which follows the Purple
// Mountain Observatory's calendar): the high bits say which months have 30 days (the year's first month in the highest
// bit), the low 4 bits the leap month (0 = none; a leap month comes right after the month of the same number). Days are
// counted from 1999's 正月初一.
import 'solar_terms.dart';

const _info = [
  0x092e0, 0x0c960, 0x1a954, 0x0d4a0, 0x0da50, 0x0b552, 0x056a0, 0x155b7, 0x025d0, 0x092d0,
  0x192b5, 0x0a950, 0x0b4a0, 0x16aa4, 0x0ad50, 0x0ab59, 0x04ba0, 0x0a5b0, 0x0a576, 0x052b0,
  0x0a930, 0x0e954, 0x06aa0, 0x0ad50, 0x09b52, 0x04b60, 0x14ae6, 0x0a4e0, 0x0d260, 0x1d265,
  0x0d530, 0x05aa0, 0x0d6a3, 0x096d0, 0x095db, 0x04ad0, 0x0a4d0, 0x1a4b6, 0x0d250, 0x0d520,
  0x1b545, 0x0b5a0, 0x056d0, 0x095b2, 0x049b0, 0x14977, 0x0a4b0, 0x0aa50, 0x16a55, 0x06d20,
  0x0ada0, 0x0ab63, 0x09370, 0x092f8, 0x04970, 0x064b0, 0x0d4a6, 0x0ea50, 0x06aa0, 0x156c4,
  0x0aae0, 0x092e0, 0x192e3, 0x0c960, 0x1a957, 0x0d4a0, 0x0da50, 0x0b555, 0x056a0, 0x0a6d0,
  0x0a5d4, 0x052d0, 0x152b8, 0x0a950, 0x0b4a0, 0x16aa6, 0x0ad50, 0x055a0, 0x14ba4, 0x0a5b0,
  0x052b0, 0x15273, 0x06930, 0x0e537, 0x06aa0, 0x0ad50, 0x09b55, 0x04b60, 0x0a570, 0x0a4e4,
  0x0d160, 0x1d268, 0x0d520, 0x0daa0, 0x0d6a6, 0x056d0, 0x04ae0, 0x149d4, 0x0a2d0, 0x0d150,
  0x1b252, 0x0d520,
];
final _start = DateTime.utc(1999, 2, 16); // 正月初一 of lunar year 1999
const _first = 1999;

class LunarDay {
  final int year, month, day; // month 1..12
  final bool leap;
  const LunarDay(this.year, this.month, this.day, this.leap);

  /// 正月 二月 … 十月 冬月 腊月, with 闰 in front for a leap month.
  String get monthName => '${leap ? '闰' : ''}${_months[month - 1]}月';

  /// 初一 … 初十 十一 … 二十 廿一 … 三十.
  String get dayName => day <= 10
      ? '初${_n[day]}'
      : day < 20
          ? '十${_n[day - 10]}'
          : day == 20
              ? '二十'
              : day < 30
                  ? '廿${_n[day - 20]}'
                  : '三十';

  /// 十月廿二, as a calendar writes the whole date.
  String get name => '$monthName$dayName';

  /// The year's 干支 name, 丁未 for 2027 (the cycle counts from 甲子, 1984).
  String get ganzhi => '${_gan[((year - 4) % 10 + 10) % 10]}${_zhi[((year - 4) % 12 + 12) % 12]}';

  /// 丁未年正月, for a calendar's header.
  String get yearMonth => '$ganzhi年$monthName';
}

const _months = ['正', '二', '三', '四', '五', '六', '七', '八', '九', '十', '冬', '腊'];
const _gan = ['甲', '乙', '丙', '丁', '戊', '己', '庚', '辛', '壬', '癸'];
const _zhi = ['子', '丑', '寅', '卯', '辰', '巳', '午', '未', '申', '酉', '戌', '亥'];
const _n = ['', '一', '二', '三', '四', '五', '六', '七', '八', '九', '十'];

/// The months of lunar year [_first] + [i] in order: (number, leap, days).
List<(int, bool, int)> _yearMonths(int i) {
  final v = _info[i], leap = v & 0xf, n = leap == 0 ? 12 : 13, big = v >> 4;
  final out = <(int, bool, int)>[];
  var m = 1;
  for (var j = 0; j < n; j++) {
    final isLeap = leap != 0 && j == leap;
    out.add((isLeap ? leap : m, isLeap, (big >> (n - 1 - j)) & 1 == 1 ? 30 : 29));
    if (!isLeap) m++;
  }
  return out;
}

/// The 农历 date of a day ("2027-02-06" -> 2027 正月初一), or null outside 1999-02-16 to the end of lunar 2100.
LunarDay? lunarOf(String day) {
  final p = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(day);
  if (p == null) return null;
  var left = DateTime.utc(int.parse(p[1]!), int.parse(p[2]!), int.parse(p[3]!)).difference(_start).inDays;
  if (left < 0) return null;
  for (var i = 0; i < _info.length; i++) {
    for (final (m, leap, len) in _yearMonths(i)) {
      if (left < len) return LunarDay(_first + i, m, left + 1, leap);
      left -= len;
    }
  }
  return null;
}

/// The traditional festival on a lunar day, if any. 除夕 is the last day of 腊月, the 29th in short years.
String? lunarFestival(LunarDay l) {
  if (l.leap) return null;
  if (l.month == 12 && l.day == _yearMonths(l.year - _first).last.$3) return '除夕';
  return switch ((l.month, l.day)) {
    (1, 1) => '春节',
    (1, 15) => '元宵',
    (5, 5) => '端午',
    (7, 7) => '七夕',
    (8, 15) => '中秋',
    (9, 9) => '重阳',
    (12, 8) => '腊八',
    _ => null,
  };
}

/// The small line under a date in 轻伴's calendar: a festival, else the 节气 that begins that day, else the 农历 day
/// (初一 shows the month's name instead, as paper calendars do). [red] is true for festivals and 节气.
({String text, bool red})? lunarLabel(String day) {
  final l = lunarOf(day);
  if (l == null) return null;
  final f = lunarFestival(l);
  if (f != null) return (text: f, red: true);
  final key = day.substring(0, 10), fix = _termFix[key];
  if (fix != null) return fix.isEmpty ? (text: l.day == 1 ? l.monthName : l.dayName, red: false) : (text: fix, red: true);
  final t = termOfDay(day), f2 = t.from;
  final k = '${f2.year}-${f2.month.toString().padLeft(2, '0')}-${f2.day.toString().padLeft(2, '0')}';
  if (k == key) return (text: t.term.zh, red: true);
  return (text: l.day == 1 ? l.monthName : l.dayName, red: false);
}

/// The few days 1999..2100 where a 节气 falls within minutes of midnight in Beijing and the sun sum in solar_terms.dart
/// (accurate to about a quarter of an hour) lands on the wrong side of it: the day the official calendar names ('' = none).
const _termFix = {
  '2014-03-05': '', '2014-03-06': '惊蛰',
  '2016-07-06': '', '2016-07-07': '小暑',
  '2045-07-06': '', '2045-07-07': '小暑',
  '2047-03-05': '', '2047-03-06': '惊蛰',
  '2051-03-20': '春分', '2051-03-21': '',
  '2082-01-19': '', '2082-01-20': '大寒',
  '2097-05-04': '', '2097-05-05': '立夏',
};

/// The line under 轻伴's month title: "2027 · 丁未年正月" for February 2027. The 农历 month and year are those of the
/// 15th, the month that covers most of the page ([m] counts from 0, as the calendar does).
String lunarMonthLine(int y, int m) {
  final l = lunarOf('$y-${(m + 1).toString().padLeft(2, '0')}-15');
  return l == null ? '$y' : '$y · ${l.yearMonth}';
}

/// 一月 … 十二月, the month's title in 轻伴's calendar ([m] counts from 0).
String cnMonthTitle(int m) => '${const ['一', '二', '三', '四', '五', '六', '七', '八', '九', '十', '十一', '十二'][m]}月';
