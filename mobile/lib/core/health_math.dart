/// The arithmetic behind the Apple Health / Health Connect link (lib/native/health.dart), kept apart so it can be tested
/// without a phone. Times are milliseconds since 1970, like every time in the app.
library;

/// Minutes asleep inside a fast that ran from [start] to [end].
///
/// [asleep] are the pieces a watch or ring marked as sleep (asleep, core, deep, REM); [inBed] are whole nights (a Health
/// Connect sleep session, or Apple Health's "in bed") for phones that only know when someone went to bed. The asleep pieces
/// win when there are any. Pieces that overlap (two apps saving the same night) are counted once, and only the part inside
/// the fast counts.
int asleepMinutes(List<(int, int)> asleep, List<(int, int)> inBed, int start, int end) {
  final a = _covered(asleep, start, end);
  return a > 0 ? a : _covered(inBed, start, end);
}

int _covered(List<(int, int)> pieces, int start, int end) {
  final cut = [
    for (final p in pieces)
      if (p.$2 > start && p.$1 < end) (p.$1 < start ? start : p.$1, p.$2 > end ? end : p.$2),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  var total = 0, from = 0, to = 0;
  var open = false;
  for (final p in cut) {
    if (!open || p.$1 > to) {
      if (open) total += to - from;
      from = p.$1;
      to = p.$2;
      open = true;
    } else if (p.$2 > to) {
      to = p.$2;
    }
  }
  if (open) total += to - from;
  return total ~/ 60000;
}

/// The weight to take from Health: the newest one another app saved (a smart scale, Apple Health itself), when it is
/// newer than the one Bluemoon has ([haveAt]). Points are (kg, when). Bluemoon's own writes carry the time of the weight
/// they copy, so they are never newer than it. Values outside 25 to 350 kg are someone's typo and are skipped.
(double, int)? newerWeight(List<(double, int)> points, int? haveAt) {
  (double, int)? best;
  for (final p in points) {
    if (p.$1 < 25 || p.$1 > 350) continue;
    if (best == null || p.$2 > best.$2) best = p;
  }
  if (best == null) return null;
  if (haveAt != null && best.$2 <= haveAt) return null;
  return best;
}

/// The average resting heart rate during a fast, from the readings saved inside it (most watches save one a day).
/// Null when there were none.
int? restingDuring(List<(double, int)> readings, int start, int end) {
  final inside = [for (final r in readings) if (r.$2 >= start && r.$2 <= end && r.$1 > 25 && r.$1 < 220) r.$1];
  if (inside.isEmpty) return null;
  return (inside.reduce((a, b) => a + b) / inside.length).round();
}
