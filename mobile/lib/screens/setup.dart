import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../core/core.dart';
import '../core/edition.dart';
import '../core/ramadan.dart' show ramadanOn;
import '../core/season.dart';
import '../core/takeout_pass.dart' show passWeekMin;
import '../native/haptics.dart';
import '../native/location.dart';
import '../native/takeout_shield.dart';
import '../state/friends.dart';
import '../state/season.dart';
import '../state/store.dart';
import '../ui/fmt.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/orb.dart';
import '../ui/papercut.dart';
import '../ui/ph.dart';
import '../ui/roll.dart';
import '../ui/ruler.dart';
import '../ui/sheet.dart';
import '../ui/sky.dart' show SkyTheme;
import '../ui/spring_look.dart';
import '../ui/theme.dart';
import '../ui/wheel.dart';
import 'days.dart' show numTxt;
import 'cn_consent.dart';
import 'friends_sheets.dart' show frSignInSheet;
import 'friends_sky_cn.dart' show cnBrush, cnSong;
import 'import_sheets.dart';
import 'today.dart';
import '../core/now.dart';

part 'setup_cn.dart';
part 'setup_spring.dart';
part 'setup_steps.dart';

/// Setup, built like the web app's (js/app.js, "setup" and "the onboarding moon story"):
/// welcome, why you fast, your sky (location), plan, the health check, your starting point (only for "Lose weight"), You're set.
/// ONE moon carries the whole setup: big on the welcome (drag it full), small in the header as the progress on the steps
/// between, big again on You're set, where it fills, turns into the sun by day, and flies into Today's disc on Open Bluemoon.
/// For people who have fasted before, the last question brings their past fasts from another app (Days and Me keep a way in).

const _spr = Cubic(.2, 1, .3, 1); // the web app's --spr
const _glide = Cubic(.32, .72, 0, 1); // the moon moving between its places
const _navy = Color(0xFF0E1430);

/// How far inside the moon's 236 box its small night ends on You're set. The moon's own edge is 84 from the middle
/// of that box (the ball of `ui/orb.dart`). The night used to end at 236 * .13, a rim about three units wide round
/// the moon, which stood round the full moon as a dark ring until the sky came (Tengbo, 2026-12-24, of 轻伴's last
/// page on the evening sky: "最后月亮快结束的时候 会先有一圈黑色的外圈 然后再变白 … 那个黑的能不能去掉", then
/// "bluemoon也去掉"). Now it ends two units inside the moon's edge in both apps: still behind the unlit part while
/// the moon fills, never beside it. (Half a unit inside still left a dark hairline where the moon's soft edge let
/// it through.)
const double obFinNight = 118 - 82;

/// How long the night takes to draw in under the moon when the moon leaves the header for You're set. At the moon's
/// own 950 ms the header's night travelled down with it and thinned away, a dark rim round the moon for about half a
/// second of the glide (0.310.1; frames every 50 ms after 0.310.0 took the ring off the resting moon).
const obFinNightMs = 200;

/// The answers so far (the web app's `ob`). Nothing is kept until Open Bluemoon.
String _ymd(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

class SetupAnswers {
  String fasted = 'first';
  String? sex; // 轻伴 only: 'f' or 'm', asked on the health step; null when left empty
  bool? takeout; // 轻伴 only: her tap on the takeout question (好，帮我挡住 / 先不用); null until she taps, which reads as the shield's own state, off on a new phone
  List<String> why = [];
  String? whyLast;
  List<String> safe = [];
  String? plan;
  bool planAuto = false;
  String start = '20:00';
  double kg = 70;
  String unit = 'kg';
  double? goal;
  bool skip = false, bodyDone = false, filled = false;
  int? customH;
  bool geoBusy = false;
  String geoWhy = '';
  ImpDone? imp; // the fasts a file brought in on the import step
  // the birthday on the starting point (it gives the age): the wheel starts on a made-up date and nothing is set until
  // it has been turned, so Continue waits for it
  DateTime? bday;
  DateTime bdDraft = DateTime(Now.dt().year - 30, 1, 1);
  int? get ageNow => bday == null ? null : ageOn(_ymd(bday!), Now.dt());


  bool has(String k) => why.contains(k);
  bool get risky => safe.isNotEmpty && !safe.contains('none');
  bool get before => fasted == 'before';

  /// welcome, why, sky, plan, safety, then the starting point (birthday and weights) only for "Lose weight" (never in Care mode), then for people who
  /// have fasted before their past fasts from another app (the last question, so tired people can skip it), then You're set
  ///
  /// Since 0.278.0 in 轻伴 and 0.312.0 in Bluemoon ([newSetup], setup_cn.dart) one thing is asked a page: the plan is
  /// fasted before, how long and what time, and the starting point is the birthday, the weight and the goal.
  ///
  /// 轻伴 on an iPhone that can shield apps asks once, after the health answers, whether to block takeout apps while
  /// fasting (0.281.0, Tengbo picked "甲 单独问一页"); never in Care mode, where the feature does not exist.
  List<String> flow() => newSetup
      ? [
          'welcome', 'why', 'sky', 'before', 'hours', 'start', 'safety',
          if (isChina && TakeoutShield.i.ready && !risky) 'takeout',
          if (has('lose') && !risky && !skip) ...['bday', 'weight', 'goal'],
          // Bluemoon: fasts from another app, the last question and only for someone who has fasted before
          if (!isChina && before) 'import',
          'summary',
        ]
      : ['welcome', 'why', 'sky', 'plan', 'safety', if (has('lose') && !risky && !skip) 'body', if (before) 'import', 'summary'];

  /// setup has no fasts yet: 23 h for people who have fasted before, 16 h for first-timers, 13 h in Care mode
  int cMax() => customMax(Profile(fastedBefore: before, safety: risky), const []);
  int ch(int storeH) => math.min(customH ?? storeH, cMax());
}

class SetupScreen extends StatefulWidget {
  final Store store;

  /// after Open Bluemoon, once the sun has landed on Today
  final VoidCallback onGone;

  /// Open Bluemoon was tapped and this layer starts to leave: the app under it gets the second before [onGone] to put
  /// its tab bar up, so the bar is there when Today shows through (0.278.0; Apple's own bar takes a moment to arrive)
  final VoidCallback? onLeaving;
  const SetupScreen({super.key, required this.store, required this.onGone, this.onLeaving});
  @override
  State<SetupScreen> createState() => SetupState();
}

class _Moon extends ChangeNotifier {
  void ping() => notifyListeners();
}

class SetupState extends State<SetupScreen> with TickerProviderStateMixin {
  final ob = SetupAnswers();
  Store get s => widget.store;
  int step = 0;

  // ---------- moving between steps: forward pushes from the right, back reverses the same path ----------
  int? other; // the step under the moving one during a move
  int dir = 1;
  late final AnimationController nav = AnimationController(vsync: this, duration: const Duration(milliseconds: 550));
  bool swiping = false;
  bool _rawNav = false; // a swipe drives the move itself (and lets go with its own spring), so no curve on top
  double _sx0 = 0, _sv = 0, _slx = 0;
  Duration _slt = Duration.zero;
  int arrival = 0; // a new arrival plays the step's entrance once
  final _arrivalOf = <String, int>{'welcome': 0};
  bool stagger = true;
  bool _toBusy = false; // 轻伴's takeout question is waiting on Apple's permission and list
  final _pageKeys = <String, GlobalKey>{};
  final _slotKeys = <String, GlobalKey>{};
  GlobalKey pageKey(String k) => _pageKeys[k] ??= GlobalKey(debugLabel: 'page-$k');
  GlobalKey slotKey(String k) => _slotKeys[k] ??= GlobalKey(debugLabel: 'slot-$k');
  String? openPk; // the wheel that is open (one at a time)
  int roll = 0; // the big number rolls when this changes
  Timer? _geoSlow;
  int _geoTok = 0;
  TapGestureRecognizer? _whereTap; // the import step's "Where do I find my file?"

  // ---------- the one moon ----------
  final _moon = _Moon();
  late final Ticker _ticker = createTicker(_onTick);
  late final AnimationController mv = AnimationController(vsync: this, duration: const Duration(milliseconds: 950));
  Rect? _from, _to;
  /// Today's disc, measured behind setup (Today is already there under it), so You're set can rest its moon exactly
  /// where Today's will be: Open Bluemoon then hands over without a jump (Tengbo, 2026-12-04: "not perfectly aligned
  /// with today tab one, it needs to be moved down a bit").
  Rect? todayOrb;
  String kind = 'wel'; // wel, head, fin
  double p = 0, moonV = 1;
  int boost = 0;
  bool _drag = false, _full = false;
  double _pull = 0, _dx0 = 0;
  ({double from, double to, double t0})? _tw;
  ({double t0, double p0, bool sun, bool turned})? _fin;
  double _t = 0, _last = 0;
  // You're set: the sky arrives (dawn by day, the night sky after dark)
  String finSky = '';
  int finAt = 0; // when the sky arrived: the day's colours are Today's for that moment
  bool finSun = false, skyOn = false, nightInk = false;
  bool leaving = false;
  double fade = 1;

  // ---------- 节后轻断季 (轻伴, the three weeks after Spring Festival): setup on paper, and the 窗花 is the moon ----------
  // Tengbo, 2026-12-10, from a prototype he could play ("OK 完美了"): the ring of 月与梅 turns slowly and follows a
  // finger; 开始 folds it into a small paper moon in the header, which waxes with every step; on the last step the
  // ring stays behind and fades, and only the middle comes out and turns into the real moon (the sun by day).
  // Drawn by [_springLayer] in setup_spring.dart; everything here is eased by the ticker.
  bool springOn = false; // fixed when setup opens: a season never starts or ends halfway through the questions
  bool spun = false; // the hint under the 窗花 leaves once a finger has turned it
  double _ang = 0, _spin = 8; // the ring: degrees, and degrees a second
  double _inner = 1; // 1 = the whole 月与梅 (the opening page), 0 = the paper moon alone (the header)
  double _wax = 0; // the paper moon: 0 the 窗花's crescent, 1 a whole disc
  double _ringA = 1, _paperA = 1, _orbA = 0;
  Rect? _ringAt; // where the ring stays behind on the last step
  double _finAt = 0;
  double? _dragA;
  Duration _dragAt = Duration.zero;

  bool _springTick(double dt) {
    final still = reduce;
    double to(double v, double target, double rate) => still ? target : v + (target - v) * (1 - math.exp(-dt * rate));
    if (_dragA == null) {
      _spin = to(_spin, still ? 0 : (kind == 'wel' ? 8 : (kind == 'head' ? 5 : 0)), 1.1);
      _ang = (_ang + _spin * dt) % 360;
    }
    final fin = kind == 'fin' || kind == 'fly', since = _t - _finAt, n = flow.length;
    _inner = to(_inner, kind == 'wel' ? 1 : 0, 9);
    // the header's moon is the 窗花's own crescent on the first question and nearly whole on the last
    _wax = to(_wax, ((p * (n - 1) - 1) / math.max(1, n - 2)).clamp(0.0, 1.0) * .78, 5);
    _ringA = to(_ringA, fin ? 0 : 1, 10);
    // The last step: the red paper moon leaves first, at once and as the small crescent it is, and Today's disc comes
    // in after it. Until 0.285.0 it filled to a whole red disc, grew to Today's size and only then gave way, so the
    // moon went red before it went white (Tengbo, 2026-12-21: "那个月亮会先变红 再变白 有没有可能把这个变红的 先fade掉
    // 或者不要了").
    _paperA = to(_paperA, fin ? 0 : 1, fin ? 12 : 6);
    _orbA = to(_orbA, fin && (still || since > .2 || kind == 'fly') ? 1 : 0, 5);
    return true;
  }

  /// For the tests: the ring's angle, how much of 月与梅 shows, the paper moon's wax, and what is fading.
  @visibleForTesting
  ({double angle, double inner, double wax, double ring, double paper, double orb}) get springCut => (angle: _ang, inner: _inner, wax: _wax, ring: _ringA, paper: _paperA, orb: _orbA);

  // ---------- Sign in from the welcome (0.145.0, Tengbo, 2026-12-04, picked "A · Line under the button") ----------
  // Someone who already has an account signs in; the backup comes back and already says setup is done, so setup fades
  // away onto Today. An account with no backup yet: setup carries on, signed in.
  bool _restoring = false, _waiting = false;
  int _syncAt = 0;

  /// [save]: from the line under Open Bluemoon on You're set (0.176.0). An account with a backup still fades onto
  /// Today with its fasts; a new account stays on You're set and says its fasts will be backed up.
  void signIn({bool save = false}) {
    Haptics.play('light');
    _waiting = true;
    _syncAt = s.cloud.at;
    frSignInSheet(context, s, back: !save, save: save);
  }

  void _cloudChanged() {
    if (!mounted || _restoring || leaving) return;
    if (s.onboarded) {
      _waiting = false;
      _restoring = true;
      setState(() {});
      s.cloud.say.value = ('Welcome back.', '欢迎回来。');
      Future.delayed(Duration(milliseconds: reduce ? 0 : 450), () {
        if (mounted) widget.onGone();
      });
      return;
    }
    final c = s.cloud;
    if (!_waiting || !c.signedIn || c.busy || (c.at == _syncAt && c.err.isEmpty)) return;
    _waiting = false;
    c.say.value = c.err.isNotEmpty
        ? ('Signed in. Your backup didn’t load yet; it will try again.', '已登录。备份暂时没能载入，稍后会再试。')
        : key == 'summary'
            ? ('Signed in. Your fasts will be backed up.', '已登录，断食记录会备份。')
            : ('Nothing saved on this account yet. Let’s set up.', '这个账号还没有备份，现在设置一下吧。');
    setState(() {});
  }

  bool get reduce => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  List<String> get flow => ob.flow();
  String get key => flow[step];

  @override
  void initState() {
    super.initState();
    springOn = s.springLook(TodayScreen.clock());
    final loc = WidgetsBinding.instance.platformDispatcher.locale;
    ob.unit = (s.lang ?? loc.languageCode) == 'zh' ? 'jin' : (loc.languageCode == 'en' && loc.countryCode == 'US' ? 'lb' : 'kg');
    nav.addStatusListener((st) {
      // only the end of a move counts: forward(from: 0) passes through dismissed, and a swipe that springs back cleans up itself
      if (st == AnimationStatus.completed) {
        if (dir < 0 && st == AnimationStatus.completed) {
          // the step behind is now the one showing
          setState(() {
            step = other ?? step;
            other = null;
          });
          return;
        }
        if (mounted) setState(() => other = null);
      }
    });
    _ticker.start();
    _moveMoon(now: true);
    s.addListener(_cloudChanged);
    s.cloud.addListener(_cloudChanged);
  }

  @override
  void dispose() {
    s.removeListener(_cloudChanged);
    s.cloud.removeListener(_cloudChanged);
    _ticker.dispose();
    nav.dispose();
    mv.dispose();
    _moon.dispose();
    _geoSlow?.cancel();
    _whereTap?.dispose();
    super.dispose();
  }

  // ---------- steps ----------
  void next() {
    if (ob.geoBusy) {
      _geoTok++; // moving on while the location is still coming: keep the time zone
      ob.geoBusy = false;
      _geoSlow?.cancel();
    }
    if (step >= flow.length - 1 || nav.isAnimating) return;
    setState(() {
      other = step;
      step++;
      dir = 1;
      openPk = null;
      _arrivalOf[flow[step]] = ++arrival;
      stagger = true;
    });
    nav.forward(from: 0);
    _arrived();
  }

  void back({bool swiped = false}) {
    if (step < 1) return;
    if (swiped) Haptics.play('light');
    setState(() {
      other = step - 1;
      dir = -1;
      openPk = null;
      if (!swiped) {
        _arrivalOf[flow[step - 1]] = ++arrival;
        stagger = true;
      } else {
        stagger = false;
      }
    });
    _rawNav = swiped;
    if (swiped) {
      nav.animateTo(1, curve: _spr, duration: const Duration(milliseconds: 350));
    } else {
      nav.forward(from: 0);
    }
    // the moon goes to where the step behind keeps it
    _arrived(target: step - 1);
  }

  void _arrived({int? target}) {
    final k = flow[target ?? step];
    if (springOn && !reduce) _spin = kind == 'wel' ? 520 : 300; // the ring spins up as it leaves, and settles
    _moveMoon(target: target);
    // Bluemoon's plan page only: 轻伴's hours page shows its number at once (Tengbo, 2026-12-21: "已经写了16小时 但是 他
    // 还是会滚动一下 我觉得没必要了 直接就放在16就行")
    if (k == 'plan') {
      Future.delayed(const Duration(milliseconds: 380), () {
        if (mounted && key == k) setState(() => roll++);
      });
    }
  }

  /// Something changed on this step: draw it again in place (no entrance, no slide).
  void refresh(VoidCallback f) {
    setState(() {
      f();
      stagger = false;
    });
  }

  // swipe right to go back, like an iPhone navigation stack (never forward: that is only ever the buttons)
  void swipeStart(DragStartDetails d) {
    if (step < 1 || nav.isAnimating || leaving) return;
    swiping = true;
    _rawNav = true;
    _sx0 = d.globalPosition.dx;
    _slx = _sx0;
    _sv = 0;
    _slt = d.sourceTimeStamp ?? Duration.zero;
    setState(() {
      other = step - 1;
      dir = -1;
      stagger = false;
    });
    nav.value = 0;
  }

  void swipeMove(DragUpdateDetails d) {
    if (!swiping) return;
    final w = context.size?.width ?? 1, dx = math.max(0.0, d.globalPosition.dx - _sx0);
    final ts = d.sourceTimeStamp ?? _slt, dt = (ts - _slt).inMicroseconds / 1000;
    if (dt > 0) _sv = .6 * _sv + .4 * ((d.globalPosition.dx - _slx) / dt);
    _slx = d.globalPosition.dx;
    _slt = ts;
    if (!reduce) nav.value = (dx / w).clamp(0.0, 1.0);
  }

  void swipeEnd(DragEndDetails d) {
    if (!swiping) return;
    swiping = false;
    final w = context.size?.width ?? 1, dx = math.max(0.0, _slx - _sx0);
    final go = dx > w * .33 || (_sv > .45 && dx > w * .08) || (reduce && dx > w * .2);
    if (go) {
      back(swiped: true);
    } else {
      // let go: spring back, the step behind tucks away
      nav.animateBack(0, curve: _spr, duration: const Duration(milliseconds: 350)).then((_) {
        if (mounted && !nav.isAnimating && nav.value == 0) setState(() => other = null);
      });
    }
  }

  // ---------- the moon: where it goes, and what it does there ----------
  /// where the moon is drawn now (its 236 box, scaled), for the alignment test
  Rect get moonRect => _now();

  Rect _now() {
    final f = _from, t = _to;
    if (f == null || t == null) return t ?? Rect.zero;
    return Rect.lerp(f, t, _glide.transform(mv.value))!;
  }

  void _moveMoon({bool now = false, int? target}) {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || leaving) return;
      final i = target ?? step, k = flow[i];
      final disc = TodayScreen.orbSpot.currentContext?.findRenderObject() as RenderBox?;
      if (disc != null && disc.attached && disc.hasSize) {
        final r = disc.localToGlobal(Offset.zero) & disc.size;
        if (todayOrb == null || (r.top - todayOrb!.top).abs() > .5 || (r.width - todayOrb!.width).abs() > .5) {
          todayOrb = r;
          if (k == 'summary') return refresh(() => _moveMoon(now: now, target: target));
        }
      }
      final nk = k == 'welcome' ? 'wel' : (k == 'summary' ? 'fin' : 'head');
      final slot = _slotKeys[k]?.currentContext?.findRenderObject() as RenderBox?;
      final page = _pageKeys[k]?.currentContext?.findRenderObject() as RenderBox?;
      if (slot == null || page == null || !slot.attached || !page.attached) return;
      final r = slot.localToGlobal(Offset.zero, ancestor: page) & slot.size;
      final jump = _to == null || now || reduce;
      _from = jump ? r : _now();
      _to = r;
      if (nk == 'fin' && kind != 'fin') {
        _ringAt = _from;
        _finAt = _t;
      }
      if (jump) {
        mv.value = 1;
      } else {
        mv.forward(from: 0);
      }
      kind = nk;
      _fin = null;
      if (nk != 'fin') {
        moonV = 1;
        if (finSky.isNotEmpty) setState(() => finSky = '');
      }
      if (nk == 'head') _tweenTo(i / (flow.length - 1), now: now);
      if (nk == 'fin') _startFin();
      _moon.ping();
    });
  }

  void _tweenTo(double to, {bool now = false}) {
    if (reduce || now) {
      p = to;
      _tw = null;
      return;
    }
    _tw = (from: p, to: to, t0: _t);
  }

  /// what the sky is doing where you are right now: the sun by day, the moon by night
  ({bool sun, String sky}) _skyNow() {
    final now = Now.ms(), pi = placeInfo(s.place, now), hp = placeHour(pi, now), sun = sunTimes(pi, now);
    final k = skyAt(hp, sun).id, day = moonAmt(hp, sun) < .5;
    return (sun: day, sky: day ? (['dawn', 'morning', 'day', 'sunset'].contains(k) ? k : 'day') : 'night');
  }

  void _startFin() {
    final nw = _skyNow();
    setState(() {
      finSky = nw.sky;
      finAt = Now.ms();
      finSun = nw.sun;
      skyOn = false;
      nightInk = false;
    });
    if (springOn) {
      // the paper moon grows into the whole moon (the sun by day) as the paper turns into the sky: nothing to fill
      p = 1;
      moonV = nw.sun ? 0 : 1;
      _tw = null;
      if (reduce) return _reveal(true);
      Future.delayed(const Duration(milliseconds: 240), () {
        if (mounted && kind == 'fin' && !skyOn) {
          Haptics.play('success');
          _reveal(false);
        }
      });
      return;
    }
    if (reduce) {
      p = 1;
      moonV = nw.sun ? 0 : 1;
      _tw = null;
      _reveal(true);
      return;
    }
    _tw = null;
    _fin = (t0: _t, p0: p, sun: nw.sun, turned: false);
  }

  void _reveal(bool now) {
    setState(() => skyOn = true);
    if (finSun) return;
    if (now) {
      setState(() => nightInk = true);
    } else {
      Future.delayed(Duration(milliseconds: springOn ? 420 : 950), () {
        if (mounted && skyOn) setState(() => nightInk = true); // the words turn white about as the page darkens
      });
    }
  }

  void _onTick(Duration e) {
    final t = e.inMicroseconds / 1e6, dt = math.min(t - _last, .05);
    _last = t;
    _t = t;
    var changed = springOn && _springTick(dt);
    if (kind == 'wel' && !springOn) {
      // rests dark, follows a drag, pulses when full
      final target = _drag ? (_pull * 1.6).clamp(0.0, 1.0) : 0.0;
      final np = p + (target - p) * (1 - math.exp(-dt * (_drag ? 18 : 5)));
      if ((np - p).abs() > 1e-4) {
        p = np;
        changed = true;
      }
      final full = p > .93;
      if (full && !_full) {
        boost++;
        Haptics.play('success');
        if (!ob.filled) setState(() => ob.filled = true);
      }
      _full = full;
    }
    final tw = _tw;
    if (tw != null) {
      final k = math.min((t - tw.t0) / .8, 1.0), ez = 1 - math.pow(1 - k, 3);
      p = tw.from + (tw.to - tw.from) * ez;
      if (k >= 1) _tw = null;
      changed = true;
    }
    final f = _fin;
    if (f != null) {
      changed = true;
      final el = (t - f.t0) * 1000;
      const go = 200.0, fill = 1200.0, turn = 900.0, rev = fill * .78;
      if (el >= go) {
        final e2 = el - go;
        p = f.p0 + (1 - f.p0) * (1 - math.pow(1 - math.min(e2 / fill, 1), 3));
        if (e2 > rev) {
          if (!f.turned) {
            _fin = (t0: f.t0, p0: f.p0, sun: f.sun, turned: true);
            Haptics.play('success');
            boost++;
            _reveal(false);
          }
          if (!f.sun) {
            if (e2 > rev + turn) {
              p = 1;
              _fin = null;
            }
          } else {
            final v = math.min((e2 - rev) / turn, 1.0), ez = v * v * (3 - 2 * v);
            moonV = 1 - ez;
            if (v >= 1) {
              moonV = 0;
              _fin = null;
            }
          }
        }
      }
    }
    if (changed || mv.isAnimating) _moon.ping();
  }

  // ---------- the location ----------
  void useLocation() {
    if (ob.geoBusy) return;
    final tok = ++_geoTok;
    var done = false;
    refresh(() {
      ob.geoBusy = true;
      ob.geoWhy = '';
    });
    // a fix can take several seconds (the permission prompt, then the radio): after 12 s say so and offer the cities;
    // if the fix still comes later (and no city was picked meanwhile) it is used quietly
    _geoSlow?.cancel();
    _geoSlow = Timer(const Duration(seconds: 12), () {
      if (done || tok != _geoTok || !mounted) return;
      done = true;
      refresh(() {
        ob.geoBusy = false;
        ob.geoWhy = 'slow';
      });
    });
    Locate.once().then((fix) {
      if (!mounted || tok != _geoTok) return;
      _geoSlow?.cancel();
      if (fix.ok) {
        s.setPlace(Place('here', lat: fix.lat, lon: fix.lon, zone: deviceZone()));
        if (done && key != 'sky') return;
        done = true;
        refresh(() {
          ob.geoBusy = false;
          ob.geoWhy = '';
        });
        return;
      }
      if (done) return;
      done = true;
      refresh(() {
        ob.geoBusy = false;
        ob.geoWhy = fix.why;
      });
    });
  }

  void pickCity() {
    _geoTok++;
    showSheet(context, (c) => _CitySheet(store: s)).then((_) {
      if (mounted) refresh(() {});
    });
  }

  // ---------- Open Bluemoon ----------
  void finish() {
    if (leaving) return;
    final risky = ob.risky, ch = ob.ch(s.customH);
    Map<String, dynamic>? body;
    if (!risky && ob.has('lose') && ob.bodyDone && !ob.skip && weightFit(age: ob.ageNow, kg: ob.kg)) {
      final g = goalVal();
      body = {'age': ob.ageNow, 'kg': (ob.kg * 10).round() / 10, 'unit': ob.unit, 'at': Now.ms(), if (g != null) 'goal': (ob.goal! * 10).round() / 10};
    }
    final from = _now();
    leaving = true; // before the store says setup is done, so the welcome's sign-in path doesn't take it for a backup
    if (isChina) s.setSex(ob.sex);
    // she said 好 to the takeout question and then gave a health answer that means Care mode: the shield is not there
    if (isChina && risky && TakeoutShield.i.on) TakeoutShield.i.setOn(false);
    s.finishSetup(why: ob.why, fastedBefore: ob.before, safe: ob.safe, plan: ob.plan, customH: ch, start: ob.start, body: body, bday: ob.bday == null || ob.skip ? null : _ymd(ob.bday!)); // a skipped starting point keeps nothing
    setState(() => leaving = true);
    widget.onLeaving?.call();
    // the sun flies into the disc on Today, then this layer fades and Today's own disc takes over
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final me = context.findRenderObject() as RenderBox?;
      final disc = TodayScreen.orbSpot.currentContext?.findRenderObject() as RenderBox?;
      if (me == null || disc == null || reduce || !disc.attached) return widget.onGone();
      final r = disc.localToGlobal(Offset.zero, ancestor: me) & disc.size;
      _from = from;
      _to = r;
      kind = 'fly';
      mv.duration = const Duration(milliseconds: 850);
      mv.forward(from: 0);
      Future.delayed(const Duration(milliseconds: 600), () {
        if (mounted) setState(() => fade = 0);
      });
      Future.delayed(const Duration(milliseconds: 1000), () {
        if (mounted) widget.onGone();
      });
    });
  }

  /// the optional goal weight, in the unit shown: only below today's weight and at most about a fifth below it
  int? goalVal() {
    final g = ob.goal;
    if (g == null) return null;
    final v = kgTo(g, ob.unit).round(), cur = kgTo(ob.kg, ob.unit).round();
    return v < cur && v >= (cur * .8).ceil() ? v : null;
  }

  // ---------- drawing ----------
  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    // The steps are built once per change; only where they sit moves with each frame (the builder below), so a move
    // between steps glides at the screen's frame rate. Each page, its shadow included, is its own layer that is only
    // slid and faded, never repainted, while it moves.
    Widget page(int i, bool shadow) {
      final k = flow[math.min(i, flow.length - 1)];
      return RepaintBoundary(
        child: DecoratedBox(
          decoration: BoxDecoration(boxShadow: shadow && !reduce ? const [BoxShadow(color: Color(0x14000000), blurRadius: 28, offset: Offset(-10, 0))] : null),
          child: RepaintBoundary(key: pageKey(k), child: stepView(math.min(i, flow.length - 1))),
        ),
      );
    }

    final o = leaving ? null : other;
    final cur = leaving ? null : page(step, o != null), under = o == null ? null : page(o, false);
    String kOf(int i) => flow[math.min(i, flow.length - 1)];
    // The page underneath never turns see-through: Today sits behind setup and would show through it. Like an
    // iPhone push, it stays solid and a dark veil dims it as the new page slides over. `dim` runs 0 (clear) to 1.
    final veil = Palette.of(context).dark ? .5 : .22;
    Widget at(Widget pg, int i, double x, double dim) => Positioned.fill(
          key: ValueKey('at-${kOf(i)}'),
          child: Transform.translate(
            offset: Offset(x, 0),
            child: Stack(fit: StackFit.expand, children: [
              pg,
              if (dim > 0) IgnorePointer(key: const ValueKey('veil'), child: ColoredBox(color: Color.fromRGBO(0, 0, 0, (dim * veil).clamp(0.0, 1.0)))),
            ]),
          ),
        );
    return AnimatedOpacity(
      opacity: _restoring ? 0 : 1,
      duration: Duration(milliseconds: reduce ? 0 : 400),
      child: IgnorePointer(ignoring: _restoring, child: PopScope(
      canPop: step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: AnimatedBuilder(
        animation: nav,
        builder: (context, _) {
          final pages = <Widget>[];
          if (cur != null) {
            final t = nav.isAnimating || o != null ? nav.value : 1.0;
            if (o == null || under == null) {
              pages.add(at(cur, step, 0, 0));
            } else if (dir > 0) {
              final k = _spr.transform(t);
              if (reduce) {
                pages.add(at(cur, step, 0, 0));
              } else {
                pages.add(at(under, o, -.3 * w * k, k));
                pages.add(at(cur, step, (1 - k) * w, 0));
              }
            } else {
              final k = _rawNav ? t : _spr.transform(t);
              if (reduce) {
                pages.add(t > .5 ? at(under, o, 0, 0) : at(cur, step, 0, 0));
              } else {
                pages.add(at(under, o, -.3 * w * (1 - k), 1 - k));
                pages.add(at(cur, step, k * w, 0));
              }
            }
          }
          // A solid floor under the pages while setup is up, so nothing behind setup shows between or through them.
          return Stack(children: [
            if (pages.isNotEmpty)
              Positioned.fill(child: ColoredBox(key: const ValueKey('setupFloor'), color: springOn ? SpringColors.setup(Palette.of(context).dark).paper : Palette.of(context).bg)),
            ...pages,
            _moonLayer(),
            // 轻伴, the first welcome on this phone: the agreement card (0.271.0, lib/screens/cn_consent.dart)
            if (!leaving && step == 0 && s.consentDue) Positioned.fill(child: CnConsent(store: s, spring: springOn, onDone: () {
              if (mounted) setState(() {});
            })),
          ]);
        },
      ),
    )));
  }

  Widget _moonLayer() => springOn ? _springLayer() : AnimatedBuilder(
        animation: Listenable.merge([mv, _moon]),
        builder: (context, _) {
          final r = _now();
          if (_to == null) return const SizedBox.shrink();
          final sc = r.width / 236, touch = kind == 'wel' && !leaving;
          final bgOn = kind == 'head' || (kind == 'fin' && !skyOn);
          final orb = Orb(
            size: 236,
            direct: true,
            p: p,
            wane: false,
            moon: moonV,
            night: true,
            full: false,
            boost: boost,
            label: L(context, 'The moon. Drag it to change the phase.', '月亮。拖动可以改变月相。'),
          );
          return Positioned(
            left: r.left,
            top: r.top,
            width: 236,
            height: 236,
            child: IgnorePointer(
              ignoring: !touch,
              child: AnimatedOpacity(
                opacity: fade,
                duration: const Duration(milliseconds: 350),
                child: Transform.scale(
                  scale: sc,
                  alignment: Alignment.topLeft,
                  child: Listener(
                    onPointerDown: (e) {
                      if (!touch) return;
                      _drag = true;
                      _dx0 = e.position.dx;
                    },
                    onPointerMove: (e) {
                      if (_drag && !reduce) _pull = (e.position.dx - _dx0) / (236 * sc);
                    },
                    onPointerUp: (_) => _drag = false,
                    onPointerCancel: (_) => _drag = false,
                    child: Stack(children: [
                      // the moon keeps its own small night in the header and on You're set until the sky arrives
                      Positioned.fill(
                        child: AnimatedPadding(
                          key: const ValueKey('obNight'),
                          duration: Duration(milliseconds: kind == 'fin' ? obFinNightMs : 950),
                          curve: _glide,
                          padding: EdgeInsets.all(kind == 'fin' ? obFinNight : 0),
                          child: AnimatedOpacity(
                            opacity: bgOn ? 1 : 0,
                            duration: const Duration(milliseconds: 500),
                            child: const DecoratedBox(decoration: BoxDecoration(color: _navy, shape: BoxShape.circle)),
                          ),
                        ),
                      ),
                      orb,
                    ]),
                  ),
                ),
              ),
            ),
          );
        },
      );
}
