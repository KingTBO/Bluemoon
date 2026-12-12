// Prayer times for Ramadan mode (0.185.0). Worked out on the phone with adhan_dart (MIT, a port of the Adhan library many
// prayer apps use), never online. Each country gets the method its own authority uses, checked against official timetables
// (Diyanet, Dubai, Kemenag, Rabita in Oslo, East London Mosque, North American mosques) in test/prayer_test.dart.
// One rule above all: iftar (Maghrib) is never earlier than the official time. Every method keeps at least
// [safeMaghribMin] minutes after sunset, as the authorities do.
// Never in the China edition (Store.ramOn is false there).
import 'package:adhan_dart/adhan_dart.dart' as a;

import 'dates.dart';
import 'sun.dart';

/// Iftar is never sooner than this many minutes after sunset, whatever the method says.
const int safeMaghribMin = 2;

/// A way of working out the times, as a person picks it in Me. [en] and [zh] are the names shown.
class PrayerMethod {
  final String id, en, zh;

  /// Asr by the Hanafi rule (shadow twice the object) unless the person picks otherwise.
  final bool hanafi;
  final a.CalculationParameters Function() _params;
  const PrayerMethod(this.id, this.en, this.zh, this._params, {this.hanafi = false});
  a.CalculationParameters params() => _params();
}

a.CalculationParameters _norway() {
  // Oslo's mosques (Rabita's timetable): dawn at 16 degrees, Isha at 15, Hanafi Asr, a few minutes' care after noon and sunset.
  // Matches Rabita's December 2026 table within a minute.
  final p = a.CalculationMethodParameters.other()
    ..fajrAngle = 16
    ..ishaAngle = 15;
  p.methodAdjustments = {a.Prayer.dhuhr: 4, a.Prayer.maghrib: 5};
  return p;
}

a.CalculationParameters _uk() {
  // London's mosques (East London Mosque's timetable): dawn at about 16.3 degrees, Isha about 14.5, sunrise 3 minutes early
  // (the end of Fajr), Dhuhr 5 and Maghrib 3 minutes after noon and sunset. Matches its Ramadan 2026 rows within 1 minute.
  final p = a.CalculationMethodParameters.other()
    ..fajrAngle = 16.3
    ..ishaAngle = 14.5;
  p.methodAdjustments = {a.Prayer.sunrise: -3, a.Prayer.dhuhr: 5, a.Prayer.maghrib: 3};
  return p;
}

a.CalculationParameters _diyanet() {
  // Diyanet's own minutes (temkin) are in the preset; 2 more on Maghrib keep iftar from ever coming before Diyanet's.
  final p = a.CalculationMethodParameters.turkiye();
  p.methodAdjustments = {...p.methodAdjustments, a.Prayer.maghrib: 9};
  return p;
}

a.CalculationParameters _isna() {
  // ISNA's angles; North American mosques add a couple of minutes after sunset.
  final p = a.CalculationMethodParameters.northAmerica();
  p.methodAdjustments = {...p.methodAdjustments, a.Prayer.maghrib: 2};
  return p;
}

a.CalculationParameters _kemenag() {
  // Indonesia's Ministry of Religious Affairs: dawn 20 degrees, Isha 18, and 2 minutes' care (ihtiyat) on every time.
  final p = a.CalculationMethodParameters.indonesian();
  p.methodAdjustments = {a.Prayer.fajr: 2, a.Prayer.dhuhr: 3, a.Prayer.asr: 2, a.Prayer.maghrib: 3, a.Prayer.isha: 2};
  return p;
}

/// Every method the person can pick, in the order Me lists them.
final List<PrayerMethod> prayerMethods = [
  PrayerMethod('mwl', 'Muslim World League', '世界穆斯林联盟', a.CalculationMethodParameters.muslimWorldLeague),
  PrayerMethod('isna', 'North America (ISNA)', '北美伊斯兰协会', _isna),
  PrayerMethod('uk', 'UK (London mosques)', '英国（伦敦清真寺）', _uk),
  PrayerMethod('mc', 'Moonsighting Committee', '新月观测委员会', a.CalculationMethodParameters.moonsightingCommittee),
  PrayerMethod('uqa', 'Umm al-Qura, Makkah', '乌姆古拉（麦加）', a.CalculationMethodParameters.ummAlQura),
  PrayerMethod('dubai', 'Dubai', '迪拜', a.CalculationMethodParameters.dubai),
  PrayerMethod('qatar', 'Qatar', '卡塔尔', a.CalculationMethodParameters.qatar),
  PrayerMethod('kuwait', 'Kuwait', '科威特', a.CalculationMethodParameters.kuwait),
  PrayerMethod('egypt', 'Egyptian General Authority', '埃及测绘总局', a.CalculationMethodParameters.egyptian),
  PrayerMethod('karachi', 'Karachi', '卡拉奇', a.CalculationMethodParameters.karachi),
  PrayerMethod('diyanet', 'Diyanet (Türkiye)', '土耳其宗教事务局', _diyanet),
  PrayerMethod('kemenag', 'Kemenag (Indonesia)', '印尼宗教部', _kemenag),
  PrayerMethod('singapore', 'Singapore and Malaysia', '新加坡和马来西亚', a.CalculationMethodParameters.singapore),
  PrayerMethod('norway', 'Norway (Oslo mosques)', '挪威（奥斯陆清真寺）', _norway, hanafi: true),
];

PrayerMethod prayerMethod(String? id) => prayerMethods.firstWhere((m) => m.id == id, orElse: () => prayerMethods.first);

/// The method a country's own authority uses, chosen from the place's country (ISO code). France is left on the
/// Muslim World League: its mosque unions disagree (Tengbo, 2026-12-09: skip France).
String defaultPrayerMethod(String? cc) {
  switch (cc) {
    case 'NO':
      return 'norway';
    case 'GB':
    case 'IE':
      return 'uk';
    case 'US':
    case 'CA':
      return 'isna';
    case 'TR':
    case 'DE':
      return 'diyanet';
    case 'AE':
      return 'dubai';
    case 'SA':
      return 'uqa';
    case 'QA':
      return 'qatar';
    case 'KW':
      return 'kuwait';
    case 'EG':
      return 'egypt';
    case 'PK':
    case 'BD':
      return 'karachi';
    case 'ID':
      return 'kemenag';
    case 'SG':
    case 'MY':
    case 'BN':
      return 'singapore';
    default:
      return 'mwl';
  }
}

/// The country (ISO code) of a place, from its time zone: a picked city's zone, the phone's zone, or a listed city's.
String? placeCountry(Place? p) {
  String? zone;
  if (p == null || p.key == 'zone' || (p.key == 'here' && p.zone == null)) {
    zone = deviceZone();
  } else if (p.zone != null) {
    zone = p.zone;
  } else {
    zone = CITIES[p.key]?.zone;
  }
  return zoneSpot(zone)?.cc;
}

/// One day's times. Each is a moment (milliseconds since 1970, UTC); [hour] turns one into the place's clock.
class PrayerDay {
  final int fajr, sunrise, dhuhr, asr, maghrib, isha;
  final double off;
  const PrayerDay(this.fajr, this.sunrise, this.dhuhr, this.asr, this.maghrib, this.isha, this.off);

  /// The six moments in order: Fajr, Sunrise, Dhuhr, Asr, Maghrib, Isha.
  List<int> get all => [fajr, sunrise, dhuhr, asr, maghrib, isha];

  /// Hours since midnight in the place's own clock, like the web app's prayerTimes.
  double hour(int ms) => (((ms / H + off) % 24) + 24) % 24;
}

/// The day's prayer times at a place. The day is the place's own date at [at] (now if left out).
/// [hanafi] overrides the method's Asr rule; [ramadan] gives Umm al-Qura its Ramadan Isha (two hours after sunset).
PrayerDay prayerDay(PlaceInfo pi, String? method, {int? at, bool? hanafi, bool ramadan = false}) {
  final m = prayerMethod(method);
  final p = m.params();
  p.madhab = (hanafi ?? m.hanafi) ? a.Madhab.hanafi : a.Madhab.shafi;
  p.highLatitudeRule = a.HighLatitudeRule.recommended(a.Coordinates(pi.lat, pi.lon));
  // Inside the polar circle (Tromsø in winter) the times come from the nearest latitude where the sun rises and sets.
  p.polarCircleResolution = a.PolarCircleResolution.aqrabBalad;
  if (ramadan && m.id == 'uqa') p.ishaInterval = 120;
  final local = DateTime.fromMillisecondsSinceEpoch((at ?? DateTime.now().millisecondsSinceEpoch) + (pi.off * H).round(), isUtc: true);
  final t = a.PrayerTimes(
      date: DateTime.utc(local.year, local.month, local.day), coordinates: a.Coordinates(pi.lat, pi.lon), calculationParameters: p);
  int ms(DateTime d) => d.millisecondsSinceEpoch;
  final sunset = ms(t.sunset);
  // Iftar is never early: at least [safeMaghribMin] minutes after sunset.
  final maghrib = ms(t.maghrib) < sunset + safeMaghribMin * 60000 ? sunset + safeMaghribMin * 60000 : ms(t.maghrib);
  return PrayerDay(ms(t.fajr), ms(t.sunrise), ms(t.dhuhr), ms(t.asr), maghrib, ms(t.isha), pi.off);
}
