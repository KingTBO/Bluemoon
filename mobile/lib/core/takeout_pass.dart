import 'dart:math' as math;

import 'dates.dart';

/// 轻伴's takeout pass (0.280.0; lib/native/takeout_shield.dart). Testers found "end the fast to open a takeout app" too
/// harsh (Tengbo, 2026-12-21: "which is too harsh"), and a pass on every fast would undo the shield ("that will
/// completely break the purpose of this feature"), so there are 15 minutes a week, used in pieces ("day 1 you use 3
/// mins then you still have 12 mins left"). The fast keeps running while the apps are open.
///
/// The minutes are counted by the clock from the moment she opens the apps, never by what she does inside them: Apple's
/// own usage meter fires early on iOS 26, and this way the app still learns nothing about her use. She opens 10 minutes
/// or all that is left; putting the shield back early, or ending the fast, gives the whole minutes not used back. The
/// week starts again on Monday at midnight, by the phone's time, and nothing carries over. Kept on the phone only.
const passWeekMin = 15;

/// What one opening takes when more than this is left.
const passStep = 10;

/// How long before the end the one quiet notification comes, so nobody is cut off while paying.
const passWarnMs = 2 * 60000;

class TakeoutPass {
  /// The Monday (a day key) of the week [used] belongs to.
  final String week;

  /// Minutes taken this week, an open pass included.
  final int used;

  /// When the open pass began and ends (ms), 0 with none.
  final int from, until;

  const TakeoutPass({this.week = '', this.used = 0, this.from = 0, this.until = 0});

  factory TakeoutPass.from(Map<String, dynamic>? m) => TakeoutPass(
        week: m?['week'] is String ? m!['week'] as String : '',
        used: (m?['used'] as num?)?.toInt() ?? 0,
        from: (m?['from'] as num?)?.toInt() ?? 0,
        until: (m?['until'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {'week': week, 'used': used, 'from': from, 'until': until};

  @override
  bool operator ==(Object other) => other is TakeoutPass && other.week == week && other.used == used && other.from == from && other.until == until;

  @override
  int get hashCode => Object.hash(week, used, from, until);

  @override
  String toString() => 'TakeoutPass($week, $used, $from, $until)';
}

/// The week a moment belongs to: its Monday as a day key (ios/TakeoutShield reads the same key for its own line).
String passWeekKey(int now) => mondayOf(now);

/// Minutes she can still open this week.
int passLeft(TakeoutPass p, int now) => p.week == mondayOf(now) ? (passWeekMin - p.used).clamp(0, passWeekMin) : passWeekMin;

/// The apps are open now.
bool passOpen(TakeoutPass p, int now) => p.until > now;

/// Whole minutes of the open pass still to come, rounded up for showing ("还剩 6 分钟").
int passOpenMin(TakeoutPass p, int now) => passOpen(p, now) ? ((p.until - now) / 60000).ceil() : 0;

/// What the question offers: 10 minutes, or all that is left; one choice when no more than 10 are left.
List<int> passChoices(int left) => left <= 0 ? const [] : left > passStep ? [passStep, left] : [left];

/// Opens the apps for [minutes] from [now]; unchanged when a pass is open or that much is not left.
TakeoutPass passGrant(TakeoutPass p, int now, int minutes) {
  final left = passLeft(p, now);
  if (minutes <= 0 || minutes > left || passOpen(p, now)) return p;
  return TakeoutPass(week: mondayOf(now), used: passWeekMin - left + minutes, from: now, until: now + minutes * 60000);
}

/// The pass ends at [at] (she put the shield back, or the fast ended): the whole minutes not used go back to the week
/// they were taken from, never more than this pass took. A pass that ran out by itself only loses its times.
TakeoutPass passEnd(TakeoutPass p, int at) {
  if (p.until <= 0) return p;
  final a = math.max(at, p.from), back = p.until > a ? (p.until - a) ~/ 60000 : 0;
  return TakeoutPass(week: p.week, used: math.max(0, p.used - back), until: 0);
}

/// What is true at [now]: a pass that is over is closed, one cut short by the fast's end at [fastEnd] (null while a
/// fast runs) gives its minutes back, and a new week starts from nothing.
TakeoutPass passSettle(TakeoutPass p, int now, {int? fastEnd}) {
  var out = p;
  if (out.until > 0 && fastEnd != null) out = passEnd(out, math.min(fastEnd, now));
  if (out.until > 0 && out.until <= now) out = passEnd(out, now);
  if (out.until == 0 && out.week != mondayOf(now) && (out.week.isNotEmpty || out.used != 0)) out = const TakeoutPass();
  return out;
}
