import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:health/health.dart';

import '../core/fasts.dart';
import '../core/health_math.dart';
import '../state/store.dart';

/// Apple Health (iPhone) and Health Connect (Android): the one place where watches, rings and scales from every brand
/// (Apple Watch, Samsung, Garmin, Oura, Withings...) already save their data. Research and the free/Plus rule:
/// https://claude.ai/artifact/AD67YSLodrccQDKK2uJD6N (Tengbo, 30 Nov 2026).
///
/// What Bluemoon does with it, each part off until the person turns it on in Me (Store.health):
///  * w  — the newest weight from a scale replaces the weight in About you (never in Care mode, never shared with friends);
///  * ww — a weight typed into Bluemoon is saved to Health too (never in Care mode);
///  * s  — the hours asleep during each fast, shown on the fast in Days;
///  * h  — the resting heart rate during each fast, shown on the fast in Days.
/// Bluemoon never writes a fast: neither Health has a fasting type, and saving one as anything else would be false data.
/// What is read stays on this phone (its own save, outside the backup); only the choices above are backed up.
class HealthLink extends ChangeNotifier {
  HealthLink._();
  static final HealthLink i = HealthLink._();

  /// Where the data comes from: the phone's Health in the app, a fake in tests.
  static HealthSource source = PluginHealthSource();

  /// 'ok' (Health is there), 'install' (an older Android without the Health Connect app: Me offers to install it),
  /// 'none' (no Health on this phone: a work profile, a phone without Google's services in mainland China...): Me hides the row.
  String status = 'none';
  bool get ready => status == 'ok';

  /// What was read for each fast, by its start time: (minutes asleep, resting heart rate or null).
  final Map<int, (int, int?)> perFast = {};
  static const _key = 'lightly:health';
  static const _days = 30; // Health Connect lets an app read 30 days back without asking for the whole history
  Store? _s;
  String _wrote = ''; // the weight last saved to Health, as 'kg@time', so each one is saved once
  bool _busy = false;

  /// Called once when the app opens.
  void attach(Store s) {
    _s = s;
    _load();
    s.addListener(_changed);
    AppLifecycleListener(onResume: refresh);
    refresh();
  }

  void _load() {
    try {
      final raw = _s?.prefs?.getString(_key);
      if (raw == null) return;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      _wrote = j['wrote'] as String? ?? '';
      for (final e in ((j['fasts'] as Map?) ?? const {}).entries) {
        final v = e.value as List;
        perFast[int.parse('${e.key}')] = ((v[0] as num).toInt(), (v.length > 1 && v[1] != null) ? (v[1] as num).toInt() : null);
      }
    } catch (_) {
      // a damaged save: read again
    }
  }

  void _save() {
    _s?.prefs?.setString(
      _key,
      jsonEncode({
        'wrote': _wrote,
        'fasts': {for (final e in perFast.entries) '${e.key}': [e.value.$1, e.value.$2]},
      }),
    );
  }

  /// Forgets everything read (Erase everything, or every switch turned off).
  void forget() {
    perFast.clear();
    _wrote = '';
    _s?.prefs?.remove(_key);
    notifyListeners();
  }

  bool _on(String k) => _s?.health[k] == true;

  /// Tests start each case from nothing.
  @visibleForTesting
  void reset() {
    if (_s != null) _s!.removeListener(_changed);
    _s = null;
    perFast.clear();
    _wrote = '';
    status = 'none';
    _busy = false;
  }

  /// Asks the phone for the parts the person turned on. True when Health answered (on iPhone that does not say whether
  /// reading was allowed: Apple never tells an app; it just sees no data).
  Future<bool> ask() async {
    final s = _s;
    if (s == null) return false;
    final ok = await source.ask(
      readWeight: _on('w'),
      writeWeight: _on('ww'),
      sleep: _on('s'),
      heart: _on('h'),
    );
    await refresh();
    return ok;
  }

  /// Reads what is new: when the app opens, comes back, or a switch changes.
  Future<void> refresh() async {
    final s = _s;
    if (s == null || _busy) return;
    _busy = true;
    try {
      status = await source.status();
      if (!ready) return;
      if (!s.health.values.any((v) => v)) {
        if (perFast.isNotEmpty) forget();
        return;
      }
      if (_on('w') && !s.care) await _pullWeight(s);
      if (_on('s') || _on('h')) await _pullFasts(s);
      _pushWeight(s);
    } catch (e) {
      debugPrint('health: $e');
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// The newest weight from a scale replaces About you's weight. Only when About you exists: Health has no age, and the
  /// weight alone means nothing to Bluemoon. body['at'] is when setup saved the age (the yearly age bump counts from it),
  /// so the weight's own time goes in kgAt; start keeps the first weight for the Plus trend, as the About you wheel does.
  Future<void> _pullWeight(Store s) async {
    final b = s.body;
    if (b == null) return;
    final now = DateTime.now();
    final pts = await source.weights(now.subtract(const Duration(days: _days)), now);
    final have = (b['kgAt'] as num?)?.toInt() ?? (b['at'] as num?)?.toInt();
    final w = newerWeight(pts, have);
    if (w == null) return;
    final kg = (w.$1 * 10).round() / 10;
    s.set(() {
      s.body = {...b, 'start': b['start'] ?? b['kg'], 'kg': kg, 'kgAt': w.$2, 'src': 'health'};
    });
    _wrote = '$kg@${w.$2}'; // it came from Health: never save it back
    _save();
  }

  /// A weight typed into Bluemoon (setup, About you) goes to Health once, at the time it was typed (kgAt, else the setup
  /// time). A weight that came from Health is never saved back; one changed by hand after it is (now).
  void _pushWeight(Store s) {
    final b = s.body;
    if (!_on('ww') || s.care || !ready || b == null || b['kg'] == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    var at = (b['kgAt'] as num?)?.toInt() ?? (b['at'] as num?)?.toInt() ?? now;
    if (_wrote.isEmpty && b['src'] == 'health') return;
    if ('${b['kg']}@$at' == _wrote) return;
    if (b['src'] == 'health' && _wrote.startsWith('${b['kg']}@')) return;
    if (b['src'] == 'health') at = now; // typed over a weight from Health
    final fp = '${b['kg']}@$at';
    _wrote = fp;
    _save();
    unawaited(source.writeWeight((b['kg'] as num).toDouble(), at).catchError((Object e) {
      debugPrint('health write: $e');
      return false;
    }));
  }

  /// Sleep and resting heart rate for the fasts of the last 30 days. Fasts that ended in the last two days are read again:
  /// a watch often syncs the night a little later.
  Future<void> _pullFasts(Store s) async {
    final now = DateTime.now(), from = now.subtract(const Duration(days: _days));
    final fresh = now.millisecondsSinceEpoch - 2 * 86400000;
    final todo = [
      for (final f in s.fasts)
        if (f.end != null && f.end! > from.millisecondsSinceEpoch && (!perFast.containsKey(f.start) || f.end! > fresh)) f,
    ];
    if (todo.isEmpty) return;
    final first = DateTime.fromMillisecondsSinceEpoch(todo.map((f) => f.start).reduce((a, b) => a < b ? a : b));
    final sleep = _on('s') ? await source.sleep(first, now) : (const <(int, int)>[], const <(int, int)>[]);
    final heart = _on('h') ? await source.resting(first, now) : const <(double, int)>[];
    for (final f in todo) {
      perFast[f.start] = (_on('s') ? asleepMinutes(sleep.$1, sleep.$2, f.start, f.end!) : 0, _on('h') ? restingDuring(heart, f.start, f.end!) : null);
    }
    _save();
  }

  /// What Days shows under a fast, or null: "slept 6h 40m · resting heart rate 58".
  String? lineFor(Fast f, bool zh) {
    final r = perFast[f.start];
    if (r == null) return null;
    final parts = <String>[
      if (_on('s') && r.$1 >= 10) zh ? '睡了 ${_hm(r.$1, zh)}' : 'slept ${_hm(r.$1, zh)}',
      if (_on('h') && r.$2 != null) zh ? '静息心率 ${r.$2}' : 'resting heart rate ${r.$2}',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  static String _hm(int m, bool zh) {
    final h = m ~/ 60, mm = m % 60;
    if (zh) return h == 0 ? '$mm分钟' : (mm == 0 ? '$h小时' : '$h小时$mm分');
    return h == 0 ? '${mm}m' : (mm == 0 ? '${h}h' : '${h}h ${mm}m');
  }

  void _changed() {
    final s = _s;
    if (s == null) return;
    _pushWeight(s);
  }
}

/// The phone's Health as Bluemoon uses it. Times are milliseconds since 1970.
abstract class HealthSource {
  Future<String> status();
  Future<void> install();
  Future<bool> ask({required bool readWeight, required bool writeWeight, required bool sleep, required bool heart});
  Future<List<(double, int)>> weights(DateTime from, DateTime to);
  Future<bool> writeWeight(double kg, int at);

  /// (asleep pieces, in-bed or whole-night pieces)
  Future<(List<(int, int)>, List<(int, int)>)> sleep(DateTime from, DateTime to);
  Future<List<(double, int)>> resting(DateTime from, DateTime to);
}

/// The real one: the health package (HealthKit on iPhone, Health Connect on Android).
class PluginHealthSource implements HealthSource {
  final Health _h = Health();
  bool _configured = false;

  bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  Future<void> _cfg() async {
    if (_configured) return;
    await _h.configure();
    _configured = true;
  }

  // the parts of a night that count as asleep, and the whole night for phones that only know bedtimes
  List<HealthDataType> get _asleep => [HealthDataType.SLEEP_ASLEEP, HealthDataType.SLEEP_LIGHT, HealthDataType.SLEEP_DEEP, HealthDataType.SLEEP_REM];
  List<HealthDataType> get _night => [_ios ? HealthDataType.SLEEP_IN_BED : HealthDataType.SLEEP_SESSION];

  @override
  Future<String> status() async {
    if (kIsWeb || !(_ios || defaultTargetPlatform == TargetPlatform.android)) return 'none';
    try {
      await _cfg();
      if (_ios) return 'ok';
      return switch (await _h.getHealthConnectSdkStatus()) {
        HealthConnectSdkStatus.sdkAvailable => 'ok',
        HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired => 'install',
        _ => 'none',
      };
    } catch (_) {
      return 'none';
    }
  }

  @override
  Future<void> install() async {
    try {
      await _h.installHealthConnect();
    } catch (_) {}
  }

  @override
  Future<bool> ask({required bool readWeight, required bool writeWeight, required bool sleep, required bool heart}) async {
    await _cfg();
    final types = <HealthDataType>[], perms = <HealthDataAccess>[];
    void add(HealthDataType t, HealthDataAccess a) {
      if (!_h.isDataTypeAvailable(t)) return;
      types.add(t);
      perms.add(a);
    }

    if (readWeight || writeWeight) {
      add(HealthDataType.WEIGHT, readWeight && writeWeight ? HealthDataAccess.READ_WRITE : (writeWeight ? HealthDataAccess.WRITE : HealthDataAccess.READ));
    }
    if (sleep) {
      for (final t in [..._asleep, ..._night]) {
        add(t, HealthDataAccess.READ);
      }
    }
    if (heart) add(HealthDataType.RESTING_HEART_RATE, HealthDataAccess.READ);
    if (types.isEmpty) return false;
    try {
      return await _h.requestAuthorization(types, permissions: perms);
    } catch (e) {
      debugPrint('health ask: $e');
      return false;
    }
  }

  Future<List<HealthDataPoint>> _read(List<HealthDataType> types, DateTime from, DateTime to) async {
    await _cfg();
    final ok = [for (final t in types) if (_h.isDataTypeAvailable(t)) t];
    if (ok.isEmpty) return const [];
    try {
      return await _h.getHealthDataFromTypes(types: ok, startTime: from, endTime: to);
    } catch (e) {
      debugPrint('health read: $e');
      return const [];
    }
  }

  static double _num(HealthDataPoint p) => p.value is NumericHealthValue ? (p.value as NumericHealthValue).numericValue.toDouble() : 0;

  @override
  Future<List<(double, int)>> weights(DateTime from, DateTime to) async => [
        for (final p in await _read([HealthDataType.WEIGHT], from, to)) (_num(p), p.dateFrom.millisecondsSinceEpoch),
      ];

  @override
  Future<bool> writeWeight(double kg, int at) async {
    await _cfg();
    return _h.writeHealthData(
      value: kg,
      type: HealthDataType.WEIGHT,
      startTime: DateTime.fromMillisecondsSinceEpoch(at),
      recordingMethod: RecordingMethod.manual,
    );
  }

  @override
  Future<(List<(int, int)>, List<(int, int)>)> sleep(DateTime from, DateTime to) async {
    final pts = await _read([..._asleep, ..._night], from, to);
    (int, int) span(HealthDataPoint p) => (p.dateFrom.millisecondsSinceEpoch, p.dateTo.millisecondsSinceEpoch);
    return (
      [for (final p in pts) if (_asleep.contains(p.type)) span(p)],
      [for (final p in pts) if (_night.contains(p.type)) span(p)],
    );
  }

  @override
  Future<List<(double, int)>> resting(DateTime from, DateTime to) async => [
        for (final p in await _read([HealthDataType.RESTING_HEART_RATE], from, to)) (_num(p), p.dateFrom.millisecondsSinceEpoch),
      ];
}
