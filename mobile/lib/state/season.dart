import '../core/core.dart';
import '../core/edition.dart';
import '../core/season.dart';
import 'store.dart';

/// 轻伴's 「节后轻断季」 on this phone (rules: lib/core/season.dart). Bluemoon never has it.
extension SpringStore on Store {
  /// Which day of the season it is (1 to 21), or null: outside it, or not the China edition.
  int? springDay(int now) => isChina ? springDayOf(dayKey(now), preview: springPreview) : null;

  SpringSeason? springSeason(int now) => isChina ? springSeasonOf(dayKey(now), preview: springPreview) : null;

  /// 元宵 night (the 15th of the first month): from noon of 元宵 to noon the next day, while the moon is up ([moon]),
  /// with the season's look on. The test page's preview takes its day 7 for 元宵.
  bool springLanternNight(int now, bool moon) {
    if (!moon || !springLook(now)) return false;
    final h = DateTime.fromMillisecondsSinceEpoch(now).hour, k = h < 12 ? addDays(dayKey(now), -1) : dayKey(now);
    if (springPreview != null) return springDayOf(k, preview: springPreview) == 7;
    return lanternDays.contains(k);
  }

  /// Whether the screens wear the season's look now: in season, and Me's 节日外观 is on.
  bool springLook(int now) => festive && springDay(now) != null;

  /// Me, 节日外观. Off = the everyday look; the season's dates go on either way.
  void setFestive(bool v) {
    festive = v;
    v ? prefs?.remove(Store.festiveOffKey) : prefs?.setBool(Store.festiveOffKey, true);
    refresh();
  }

  /// The test page's preview: today becomes day [day] of a pretend season (null ends it), so the screens can be seen
  /// before February 2027. This phone only; it changes no fast and nothing that is backed up.
  void setSpringPreview(int? day, int now) {
    springPreview = day == null ? null : addDays(dayKey(now), 1 - day);
    day == null ? prefs?.remove(Store.springPreviewKey) : prefs?.setString(Store.springPreviewKey, springPreview!);
    refresh();
  }
}
