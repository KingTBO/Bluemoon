import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/services.dart';

import '../core/core.dart';
import '../core/ramadan.dart';
import '../native/haptics.dart';
import '../native/sounds.dart';
import '../native/takeout_shield.dart';
import '../core/lunar.dart';
import '../core/season.dart';
import '../core/still_words.dart';
import '../state/ram.dart';
import '../state/season.dart';
import 'moons.dart';
import 'prayer_sheet.dart';
import '../state/store.dart';
import '../ui/body_signs.dart';
import '../ui/first_hints.dart';
import '../ui/fmt.dart';
import '../ui/icons.dart';
import '../ui/ph.dart';
import '../ui/l10n.dart';
import '../ui/moon_closeup.dart';
import '../ui/fasted_window.dart';
import '../ui/moon_still.dart';
import '../ui/orb.dart';
import '../ui/sheet.dart';
import '../ui/sky.dart';
import '../ui/spring_card.dart';
import '../ui/spring_look.dart';
import '../ui/spring_moment.dart';
import 'friends_sky_cn.dart' show cnSong;
import '../ui/theme.dart';
import '../ui/today_parts.dart';
import '../ui/toast.dart';
import '../ui/today_dial.dart';
import '../core/edition.dart';
import 'last_fast_sheet.dart';
import 'me_sheets.dart';
import 'ram_eid.dart';
import 'takeout_sheet.dart' show takeoutPassSheet;
import 'today_sheets.dart';
import '../ui/platform_look.dart';
import '../ui/qb_day.dart';
import '../ui/aurora.dart';
import '../ui/qb_light.dart';
import '../ui/qb_stars.dart';
import '../core/now.dart';

/// The sky right now for the person's place: the stage, sunrise and sunset, moon or sun (the web app's refreshSun and skyAt).
class SkyNow {
  final PlaceInfo pi;
  final Sun sun;
  final double hp, moon;
  final Sky sky;
  SkyNow(this.pi, this.sun, this.hp, this.moon, this.sky);
  factory SkyNow.of(Store s, int now) {
    final pi = placeInfo(s.place, now), sun = sunTimes(pi, now), hp = placeHour(pi, now);
    return SkyNow(pi, sun, hp, moonAmt(hp, sun), skyAt(hp, sun));
  }

  /// Today's colours for the sun's height there right now (0.291.0). [dim]: the phone is in dark mode.
  static SkyTheme look(Store s, int now, {required bool dim}) {
    final pi = placeInfo(s.place, now), h = sunHeight(pi, now);
    return SkyTheme.real(h.alt, h.hour, dim: dim);
  }
}

/// Today, built to match the web app's Today screen (js/app.js updateToday) before the creative team's design arrives:
/// the real sky, the moon and sun, the timer in every state, the arc, the start and finish times, the streak and the button.
class TodayScreen extends StatefulWidget {
  /// where Today's moon or sun sits, so setup's sun can fly into it on Open Bluemoon
  static final orbSpot = GlobalKey(debugLabel: 'orbSpot');
  /// Today's clock; tests set it to a moment of their own (a Ramadan evening, say).
  static int Function() clock = () => Now.ms();
  final Store store;
  const TodayScreen({super.key, required this.store});
  @override
  State<TodayScreen> createState() => TodayState();
}

class TodayState extends State<TodayScreen> with TickerProviderStateMixin {
  Timer? _tick;
  late final AnimationController _hold = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed) {
        _holding = false;
        _swallow = true; // the finger is still down: its lift must not start a new fast
        Haptics.play('medium');
        endFast();
        // like the web app (holdEnd sets --hold back to 0): the fill springs back out, so it never stays over the
        // next button (Start fast) or comes back full when the next fast starts
        _hold.animateBack(0, duration: const Duration(milliseconds: 350), curve: const Cubic(.16, 1, .3, 1));
      }
    });
  bool _holding = false, _swallow = false;
  /// the missed planned start Today offers to count from (see build), or null
  int? _late;
  String _tipTxt = '';
  int _tipUntil = 0, _tipHr = -1, _lastHour = -1, _boost = 0;
  // 轻伴's 节后轻断季 (0.303.0): each step asks the sky for a moment once, the fireworks at a Start under the moon and
  // the gold leaf at a goal under the sun (lib/ui/spring_moment.dart); the goal was passed before Today showed
  int _spFire = 0, _spBurst = 0;
  bool _spLate = false;
  ({double p, int until})? _endHold;
  bool _firstTick = true;

  // The 12-hour moment: the flame beside "Your body now" lights once per fast (Tengbo picked it from pictures,
  // 2026-12-03). At rest the controller sits at 1 (the flame simply there); the moment runs it from 0.
  late final AnimationController _kindle = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100), value: 1);
  bool _kindleFrom0 = false;
  double get _kv => _kindleFrom0 ? 0 : _kindle.value;
  // it grows from a spark to a little past its size, settles back, and a warm light swells once and fades
  static double _kScale(double v) => v < .45 ? 1.25 * Curves.easeOutCubic.transform(v / .45) : 1.25 - .25 * Curves.easeInOut.transform((v - .45) / .55);
  static double _kGlow(double v) => v <= 0 || v >= 1 ? 0 : math.sin(math.pi * v);
  // what the moon's close-up says; null when a tap on the moon opens nothing (no fast or eating window, a break, the sun)
  final _moonInfo = ValueNotifier<MoonInfo?>(null);

  // 轻伴's seals round the fasting moon (0.290.0): how they are turned and lean, and the stage a held seal says in the card
  final _qbMotion = QbMotion();
  // a finger rests on the open sky: the figures' lines and names show for as long (0.300.0, lib/ui/qb_stars.dart)
  final _skyHeld = ValueNotifier<bool>(false);
  String? _qbPeek;

  // First-time hints (ui/first_hints.dart): whether step 2 still waits for Start's toast to go, and where
  // the things they point at were drawn on the last frame, in Today's own coordinates.
  bool _upWait = false, _orbOpens = false;
  /// The first open: the words above Start fast keep their room for the rest of that visit, so nothing moves when
  /// they fade; after Start, "See how your body is doing" takes the same room.
  int? _wordsVisit; // the visit they were shown in; the room goes on the next one
  Timer? _upTimer;
  final _stackKey = GlobalKey(debugLabel: 'todayStack'), _planKey = GlobalKey(debugLabel: 'planChip'), _pillKey = GlobalKey(debugLabel: 'navPill'), _upKey = GlobalKey(debugLabel: 'upHint');
  Map<String, Rect> _rects = const {};

  Store get s => widget.store;
  int get now => TodayScreen.clock();

  final _peeking = ValueNotifier(false); // the small window behind 轻伴's pill is open: only the pill is drawn again, not the page
  final _glyphKey = GlobalKey(debugLabel: 'navGlyph'), _hoursKey = GlobalKey(debugLabel: 'navHours');

  @override
  void initState() {
    super.initState();
    // redraw on each real second, so the digits change exactly when the clock does
    void schedule() {
      _tick = Timer(Duration(milliseconds: 1000 - DateTime.now().millisecond), () {
        if (!mounted) return;
        setState(() {});
        schedule();
      });
    }

    schedule();
    MoonCloseUp.onOpen = () => s.hintDo('pull');
    MoonCloseUp.onPlace = () {
      final c = _planKey.currentContext;
      if (c != null) skySheet(c, s, plain: true);
    };
    // the stage line on a widget or the Live Activity (0.247.0): "Your body now" over Today
    s.showBody = () {
      // after the tab has turned to Today
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) nowSheet(context, s);
      });
    };
    // 轻伴's Days before the first fast (0.325.0): its row "下拉今天的月亮" turns to Today and opens the close-up, once the
    // page has turned
    s.showOrb = () {
      Timer(const Duration(milliseconds: 260), () {
        if (mounted) _orb?.open();
      });
    };
    // 轻伴's takeout pass (0.280.0): 前往轻伴 on the shield brought her here, and she is asked about her minutes. Only
    // ever after that tap of hers, never by itself (no popups on Today)
    s.showPass = () {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) takeoutPassSheet(context);
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    };
    if (TakeoutShield.i.wants) {
      TakeoutShield.i.wants = false;
      s.showPass!();
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _hold.dispose();
    _kindle.dispose();
    _moonInfo.dispose();
    _qbMotion.dispose();
    _skyHeld.dispose();
    _peeking.dispose();
    MoonCloseUp.onOpen = null;
    MoonCloseUp.onPlace = null;
    if (s.showBody != null) s.showBody = null;
    if (s.showOrb != null) s.showOrb = null;
    if (s.showPass != null) s.showPass = null;
    _upTimer?.cancel();
    super.dispose();
  }

  bool get _zh => Lang.of(context);
  String _l(String en, String zh) => _zh ? zh : en;

  /// The line under the timer: it stays when [always]; otherwise it speaks for 6 seconds when it changes (or a new hour [hr] begins) and goes quiet.
  ({String txt, bool quiet}) _tip(String txt, {bool always = false, int? hr}) {
    final t = now;
    if (txt != _tipTxt) {
      _tipTxt = txt;
      _tipUntil = t + 6000;
    }
    if (hr != null) {
      if (_tipHr >= 0 && hr > _tipHr) _tipUntil = t + 6000;
      _tipHr = hr;
    } else {
      _tipHr = -1;
    }
    return (txt: txt, quiet: txt.isEmpty || (!always && t > _tipUntil));
  }

  // ---------- start and end ----------
  /// [from]: the planned start this fast counts from, when it was missed (Today's "Start from 20:00"); null = now.
  void startFlow({int? from}) {
    final t = now;
    // a cheat day closes Start until it ends; Take back opens it again (Tengbo, 2026-12-17, which replaces 2026-12-01's
    // "a cheat day never blocks Start")
    if (s.cheatNow(t)) {
      Haptics.play('nope');
      Toast.show(context, _l('It’s your cheat day. To fast, tap Take back first.', '今天是弹性日。想断食的话，先点“收回”。'));
      return;
    }
    if (s.offNow(t) != null) {
      Haptics.play('nope');
      Toast.show(context, _l('Ready to fast? Tap End break at the top first.', '准备好断食了吗？先点上方的“结束休息”。'));
      return;
    }
    var p = s.plan;
    if (!p.long && !s.planOk(s.planId)) {
      s.normalisePlan();
      p = s.plan;
      s.save();
      Toast.show(context, _l('That plan opens later. Starting ${planLabel(p)} instead.', '那个计划稍后开放，先用 ${planLabel(p)}。'));
    }
    // a custom goal of 24 hours or more has its check first, as a 24 h or 36 h fast (0.252.0)
    if (p.custom && p.longGoal) {
      longSafety(context, s, this, p);
      return;
    }
    if (p.long) {
      final st = s.longSt(p.fast, t);
      if (st.rest36 == true) {
        planSheet(context, s, this);
        return;
      }
      if (st.st != 'ok') {
        Toast.show(context, _l('That fast isn’t available yet. Open your plan to see why.', '这个计划现在还不能用，点开计划看看原因。'));
        return;
      }
      longSafety(context, s, this, p);
      return;
    }
    beginFast(p, from: from);
  }

  void beginFast(Plan p, {int? from}) {
    final t = now;
    if (s.offNow(t) != null || s.cheatNow(t)) return;
    // never later than now, and only a start Today offered (the planned one, still before its goal)
    final at = from != null && from <= t && from == s.missedStart(t) ? from : t;
    s.hintDo('start');
    _upWait = true;
    _upTimer?.cancel();
    _upTimer = Timer(const Duration(milliseconds: 3600), () {
      if (mounted) setState(() => _upWait = false);
    });
    s.start(p, at);
    Haptics.play('medium');
    Sounds.play('start');
    // 轻伴's 节后轻断季: a fast begun while the moon is up begins with fireworks behind it (Tengbo, 2026-12-23)
    if (isChina && s.springLook(t) && SkyNow.of(s, t).moon >= .5) _spFire++;
    _lastHour = -1;
    Toast.show(
      context,
      at < t
          ? _l('Fast counted from ${clockMs(at)}. Hold the button when you want to end it.', '断食从 ${clockMs(at)} 算起。想结束时按住按钮。')
          : _l('Fast started. Hold the button when you want to end it.', '断食开始了。想结束时按住按钮。'),
    );
    setState(() {});
  }

  void endFast() {
    final c = s.cur;
    if (c == null) return;
    final t = now, hrs = (t - c.start) / H;
    final openBefore = ['16', '18', '20', '23'].where(s.planEarned).toList();
    final hadCheat = s.cheatToday(t);
    final f = s.end(t);
    if (f == null) {
      setState(() {});
      Toast.show(context, _l('Under 10 minutes, so it wasn’t saved.', '不到 10 分钟，没有保存。'));
      return;
    }
    final done = isDone(f);
    final reduce = MediaQuery.of(context).disableAnimations;
    final beat = done ? (reduce ? 300 : 850) : (reduce ? 0 : 700);
    if (!done && beat > 0) _endHold = (p: math.min(hrs / c.goalH, 1.0), until: t + beat);
    final news = ['16', '18', '20', '23'].where((i) => s.planEarned(i) && !openBefore.contains(i)).map((i) => planLabel(planById(i))).toList();
    if (done) {
      Haptics.play('success');
      _boost++;
    }
    // the hold is silent; a fast that reached its goal ends on the goal sound (Tengbo, 2026-12-07: "长按结束之后直接就用
    // 目标达成音"), one that ended early on the gentler end (kind, never a fail sound, never the goal's)
    Sounds.play(done ? 'goal' : 'end_early');
    setState(() {});
    Timer(Duration(milliseconds: beat), () {
      if (mounted) endSheet(context, s, f, news, cheatBack: hadCheat && !s.cheatToday(t));
    });
  }

  void _holdBegin() {
    if (s.cur == null || _holding) return;
    _holding = true;
    Haptics.play('light');
    // the glass grows under the finger (1.25 s, as long as the hold), silently: the sound comes when the fast ends
    _hold.forward(from: 0);
    setState(() {});
  }

  void _holdEnd() {
    if (!_holding) return;
    _holding = false;
    _hold.animateBack(0, duration: const Duration(milliseconds: 350), curve: const Cubic(.16, 1, .3, 1));
    setState(() {});
  }

  /// For screen readers and switch access: a hold can't be done there, so it asks once instead.
  void _endAsk() {
    showCupertinoDialog(
      context: context,
      builder: (c) => CupertinoAlertDialog(
        title: Text(L(c, 'End this fast?', '结束这次断食？')),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(c), child: Text(L(c, 'Keep going', '继续'))),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              Navigator.pop(c);
              endFast();
            },
            child: Text(L(c, 'End fast', '结束断食')),
          ),
        ],
      ),
    );
  }

  // ---------- the screen ----------
  // Today answers a finger both ways (Tengbo, 2026-12-03: "people swipe up, down, left and right"). Down pulls the moon
  // out of its place and it grows under the finger; up pulls the "What is happening now" sheet from the bottom. Today
  // does not scroll, so nothing else wants these. Sideways is the tabs (screens/home.dart).
  // 0 not decided yet, 1 the moon, 2 the sheet, 3 and 4 the same with Reduce Motion (nothing follows the finger: a clear
  // swipe opens it at the end), -1 nothing to open.
  int _vMode = 0;
  double _vDy = 0;
  SheetPull? _vSheet;

  OrbState? get _orb {
    OrbState? st;
    TodayScreen.orbSpot.currentContext?.visitChildElements((e) {
      if (e is StatefulElement && e.state is OrbState) st = e.state as OrbState;
    });
    return st;
  }

  void _vStart(DragStartDetails d) {
    _vMode = 0;
    _vDy = 0;
    _vSheet = null;
  }

  void _vMove(DragUpdateDetails d) {
    _vDy += d.delta.dy;
    if (_vMode == 0 && _vDy != 0) {
      final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (_vDy > 0) {
        final orb = _orb;
        _vMode = orb == null || !orb.opens ? -1 : (reduce ? 3 : (orb.pullOpen() ? 1 : -1));
      } else if (s.cur == null ? lastSheetFast(s) == null : (s.care || s.cur!.planId == 'ramadan' || s.cur!.planId == 'sunna')) {
        // during a fast "Your body now"; once it is over, "Your last fast" (Tengbo, 2026-12-03)
        _vMode = -1;
      } else if (reduce) {
        _vMode = 4;
      } else {
        _vSheet = s.cur == null ? pullLastSheet(context, s) : pullNowSheet(context, s);
        _vMode = _vSheet == null ? -1 : 2;
      }
    }
    if (_vMode == 1) MoonCloseUp.pull(_vDy);
    if (_vMode == 2) _vSheet?.move(-_vDy);
  }

  void _vEnd(double v) {
    switch (_vMode) {
      case 1:
        MoonCloseUp.release(v);
      case 2:
        _vSheet?.end(-v);
      case 3:
        if (_vDy >= 48) _orb?.open();
      case 4:
        if (_vDy <= -48) s.cur == null ? lastFastSheet(context, s) : nowSheet(context, s);
    }
    _vMode = 0;
    _vDy = 0;
    _vSheet = null;
  }

  @override
  Widget build(BuildContext context) {
    final c = SkyScope.of(context), zh = _zh, t = now;
    s.flexTick(t);
    // Ramadan mode (0.186.0): dawn starts the day's fast, sunset keeps it, closed days mark themselves kept (state/ram.dart)
    if (s.ramTick(t)) WidgetsBinding.instance.addPostFrameCallback((_) => s.save());
    if (s.ramChime) {
      // sunset kept today's fast while Today was open: one chime, the moon glows
      s.ramChime = false;
      Haptics.play('success');
      Sounds.play('goal');
      _boost++;
    }
    // Eid day (0.196.0, Tengbo picked "A · The moment"): until sunset Today is the moment itself
    if (s.ramEidNow(t)) return EidMoment(key: const ValueKey('eid'), s: s, now: t);
    final sk = SkyNow.of(s, t), sun = sk.sun, hp = sk.hp;
    final cur = s.cur, le = s.lastFast, p = s.plan;
    var mode = cur != null ? 'fast' : (le != null && le.ended && t - le.end! < s.eatFor(le) * H ? 'eat' : 'idle');
    final offA = s.offNow(t), brk = offA != null && cur == null, chd = s.cheatNow(t); // a running fast shows as a fast; a cheat day shows from tonight's skipped start until fasting starts again (0.272.1)
    if (brk || chd) mode = 'idle';
    // Ramadan by the hour (design B): [rp] the phase with the night's or day's two ends; [rw] the calendar's day 1 when
    // the person begins a day later; [rn] the evening and the night (iftar, then when suhoor ends); [ramF] today's fast
    final rmd = s.ramMode(t), rp = rmd ? s.ramPhaseAt(t) : null, ramF = cur?.planId == 'ramadan';
    final rw = rmd && cur == null && s.ramWait(t) && t < rp!.d.iftar;
    final rn = rp != null && cur == null && rp.ph.k != 'day' && !rw && !brk && !chd;
    final rs = rn && t >= rp.d.iftar ? s.ramSeasonOf(dayKey(t)) : null;
    final eidAsk = rs != null && rs.n == 29 && !s.ramAdj.eid.containsKey(rs.cal);
    final bf = rn && t >= rp.d.iftar && t - rp.d.iftar < 2 * H ? s.ramKeptFast(dayKey(t)) : null;
    final breakAsk = !eidAsk && bf != null && bf.more?['broke'] == null;
    final ramOff = rmd && cur == null && !rw && !rn && !brk && !chd && s.ramOffToday(t);
    if (rmd && cur == null) mode = 'idle';
    // tonight's real moon on a Ramadan night: its lit share and whether it is waning
    final mph = rn ? moonPhase(t) : 0.0;
    final goal = cur != null ? cur.goalH : (mode == 'eat' ? le!.goalH : p.fast.toDouble());
    final eatLen = le != null ? s.eatFor(le) : 0.0, eatEl = mode == 'eat' ? (t - le!.end!) / H : 0.0;
    final el = cur != null ? (t - cur.start) / H : 0.0;
    // In the eating window the moon rests (Tengbo, 2026-12-03, picked "B · Clock time, moon rests"): it stays as full as
    // the last fast made it, a full moon after a goal reached and a part moon after an early end, and no longer drains
    // as the window passes. Nothing on Today runs out there; the dot on the line still shows the time.
    // With no fast and no eating window (never fasted yet, the window over, a break or a cheat day) the moon and the sun
    // show as they are, whole and lit, as in Bluemoon's setup that hands its full moon to this disc (Tengbo, 2026-12-06:
    // "太阳和月亮该是什么样 就是什么样"). A new fast takes the light back to 12 o'clock and fills it again.
    double tgtP = rn ? (1 - math.cos(mph)) / 2 : (mode == 'fast' ? discFill(el, goal) : (mode == 'eat' ? discFill(hours(le!), le.goalH) : 1.0));
    final eh = _endHold;
    if (eh != null) {
      if (t < eh.until) {
        tgtP = eh.p;
      } else {
        _endHold = null;
      }
    }
    final moonNow = sk.moon >= .5;
    final skyName = zh ? sk.sky.zh : sk.sky.en;
    // in Ramadan the pill names the sky's next turn as a clock time: the countdown on Today is iftar's
    final turnAt = moonNow ? sun.rise : sun.set, countDown = (mode == 'fast' || mode == 'eat') && !rmd && !ramF && !newToday;
    // 轻伴 (0.287.0): the pill names the sky's next turn as a clock time; the moon, not the pill, says how far the fast has come
    final left = math.max(1, ((((turnAt - hp) % 24 + 24) % 24) * 60).round());
    final evEn = moonNow ? 'Sunrise' : 'Sunset', evZh = moonNow ? '日出' : '日落';
    final skyTxt = countDown ? (zh ? '${hmTxt(left, zh)}后$evZh' : '$evEn in ${hmTxt(left, zh)}') : (zh ? '$evZh ' : '$evEn ') + clockH(turnAt);
    // 轻伴 (0.301.0; Tengbo, 2026-12-22, of 「深夜 · 日出 06:36」: "有点多余 … 阐明的过多了。我们有多样的东西去阐明一件事情",
    // picked "乙 地点加日出"): the sky and the disc already say that it is night, so the pill names where this sky is
    // instead, 「商丘 · 日出 06:53」, and has no info sign; a tap opens the same sheet. Bluemoon's pill is as it was
    final navPlace = newToday ? placeWord(s.place, zh) : null;
    final sunF = cur?.planId == 'sunna'; // a sunset fast after Ramadan (0.196.0)
    // 轻伴 says what the hours are (0.321.0; Tengbo, 2026-12-27: "有人和我说 那个16小时 那个右上角 最好能加上模式 两个字
    // 这样更清楚"): beside a clock time 「16小时」 alone could be read as a time
    final chip = rmd || ramF ? _ramChip(t, rp) : (sunF ? _l('Sunset', '日落') : '${cur != null ? planById(cur.planId, cur.goalH).fast : p.fast}${_l('h', '小时模式')}');

    // The planned start has passed and nothing was started (Tengbo, 2026-12-11: people "forgot to go back to the app and
    // to start fasting"; picked "A · Planned time first"): Today keeps the planned time as its large number and the
    // yellow button counts the fast from it, with "Start now instead" under it. Inline, never a popup; only until the fast
    // it would have been reaches its goal, and not on a break, a cheat day, a birthday, in Ramadan mode or a sunset fast's day.
    final late = mode == 'idle' && !brk && !chd && !rmd && !s.birthday(t) && s.ramSunnaDay(t) == null ? s.missedStart(t) : null;
    _late = late;

    // the readout
    String k = '', alt = '';
    String? bigText;
    // the eating window's large number: a clock time in place of the seconds that count
    String? clock;
    int bigSec = 0;
    var set = false, greet = false;
    ({String txt, bool quiet}) tip = (txt: '', quiet: true);
    // The same line as it fits the card of the page since 0.311.0, which has one line for it: said short there
    // (0.314.0; the whole sentence was cut off at "if you f…"), and in full on the Long fast page of "Your body now".
    String? cardTip;
    var act = _l('Start fast', '开始断食');
    var showNow = false;
    String? lastLine; // the eating window's "Last fast" line, where "Your body now" sits during a fast
    String? restLine; // 轻伴's card with no fast (0.289.0): Today's sentence where it has a shorter one for a single line
    // a birthday is a free day (it keeps the streak, like a break day); Today only greets, quietly, when no fast is running
    final bday = s.birthday(t);
    bdayTip() => _tip(s.care ? _l('Enjoy your day.', '好好享受这一天。') : _l('Today is a free day. Your streak is safe.', '今天是自由日，连续记录不会断。'), always: true);
    if (brk) {
      final dn = math.min(offDayNo(offA, t), offA.days);
      k = _l('Day $dn of ${offA.days}', '第 $dn 天，共 ${offA.days} 天');
      bigText = offA.kind == 'travel' ? _l('Safe travels', '旅途平安') : _l('Get well soon', '早日康复');
      greet = true;
      tip = _tip(
        offA.kind == 'travel'
            ? (s.care ? _l('Enjoy your trip.', '旅途愉快。') : _l('Your streak will wait.', '连续记录会等你。'))
            : (s.care ? _l('Rest up. There is nothing to catch up on.', '好好休息，没有什么需要补的。') : _l('Rest up. Your streak is safe.', '好好休息，连续记录不会断。')),
        always: true,
      );
    } else if (chd) {
      k = _l('Cheat day', '弹性日');
      bigText = _l('Day off', '休息');
      greet = true;
      tip = _tip(_l('Your streak holds today.', '今天的连续记录保住了。'), always: true);
    } else if (ramOff) {
      // "I'm not fasting today": the day shows when iftar is, and the way back
      k = _l('Iftar at', '开斋时间');
      clock = clockMs(rp!.d.iftar);
      alt = _prayLine(t);
      tip = _tip(_l('Not fasting today. It joins your days to make up.', '今天不斋戒，已记入待补天数。'), always: true);
      act = _l('I’m fasting after all', '其实我在斋戒');
    } else if (rw) {
      k = _l('Ramadan begins', '斋月开始');
      bigText = _l('Tomorrow', '明天');
      final dn = clockMs(s.ramTimesAt(t + D).dawn);
      tip = _tip(_l('Your first day is tomorrow, as you chose. Suhoor ends at $dn.', '按你的选择，第一天是明天。封斋结束于 $dn。'), always: true);
    } else if (rn) {
      final kept = s.ramKept(dayKey(t));
      if (rp.ph.k == 'iftar') {
        k = _l('It’s time', '时间到了');
        bigText = _l('Iftar', '开斋');
        alt = _prayLine(t);
        tip = _tip(
          kept ? (bf != null && bf.more?['broke'] != null ? _l('Enjoy your iftar.', '开斋愉快。') : _l('Today’s fast is kept.', '今天的斋戒已完成。')) : _l('Time to break the fast.', '可以开斋了。'),
          always: true,
        );
      } else if (rp.ph.count) {
        // the last two hours of the night count down to dawn
        k = _l('Fast begins in', '离开始斋戒还有');
        bigSec = math.max(0, (rp.ph.toDawn * 3600).ceil());
        alt = _l('Fajr ', '晨礼 ') + clockMs(rp.a1);
      } else {
        k = _l('Suhoor ends at', '封斋结束于');
        clock = clockMs(rp.a1);
        alt = _prayLine(t);
        tip = _tip(kept && t >= rp.d.iftar ? _l('Today’s fast is kept.', '今天的斋戒已完成。') : '', always: true);
      }
      if (eidAsk) act = _l('Is Eid tomorrow?', '明天是开斋节吗？');
      if (breakAsk) act = _l('Break the fast', '开斋');
    } else if (mode == 'idle' && rmd) {
      k = _l('Dawn to sunset', '黎明到日落');
      bigText = _l('Ready', '准备好了');
      tip = _tip(_l('The fast ends at sunset, ${clockMs(rp!.d.iftar)}.', '斋戒在日落时结束，${clockMs(rp.d.iftar)}。'), always: true);
    } else if (late != null) {
      k = _l('Planned start', '计划开始');
      clock = clockMs(late);
      final fin = clockMs(late + (p.fast * H).round());
      tip = _tip(_l('From ${clockMs(late)}, you finish at $fin.', '从 ${clockMs(late)} 算起，$fin 结束。'), always: true);
      act = _l('Start from ${clockMs(late)}', '从 ${clockMs(late)} 开始');
    } else if (mode == 'idle') {
      k = s.fasts.isNotEmpty ? _l('Ready', '准备好了') : _l('First fast', '首次断食');
      bigSec = p.fast * 3600;
      set = true;
      alt = _l('${p.fast}-hour plan', '${p.fast} 小时计划');
      final r36 = p.long && p.fast == 36 ? s.longSt(36, t) : null;
      if (r36 != null && r36.rest36 == true) {
        tip = _tip(_l('36 hours opens again ${dateLbl(r36.until!, zh)}.', '36 小时断食将于 ${dateLbl(r36.until!, zh)} 再开放。'), always: true);
        act = _l('Choose a plan', '选择计划');
      } else {
        final us = s.usualStart;
        tip = _tip(
          (us != null ? _l('Your usual start is $us. ', '你习惯的开始时间是 $us。') : '') +
              _l('Start now and you finish at ${clockMs(t + (p.fast * H).round())}.', '现在开始，${clockMs(t + (p.fast * H).round())} 结束。'),
          always: true,
        );
        restLine = _l('Start now, finish at ${clockMs(t + (p.fast * H).round())}', '现在开始，${clockMs(t + (p.fast * H).round())} 结束');
      }
      if (bday) {
        k = _l('Happy birthday', '生日快乐');
        tip = bdayTip();
        restLine = null;
      }
    } else if (mode == 'fast') {
      if (el < goal) {
        final elS = (el * 3600).floor(), leftS = math.max(0, ((goal - el) * 3600).ceil());
        // on the redone Today nothing turns the time over any more, so an old choice of "Elapsed" counts only on the pages
        // that still have the large number (Ramadan and sunset fasts)
        final elapsed = s.showElapsed && !(newToday && !rmd && !ramF && !sunF);
        k = elapsed ? _l('Elapsed', '已断食') : (ramF || sunF ? _l('Iftar in', '离开斋还有') : _l('Time left', '剩余时间'));
        bigSec = elapsed ? elS : leftS;
        final pln = ramF ? _prayLine(t) : '';
        alt = elapsed ? _l('Left ', '剩余 ') + hms(leftS) : (pln.isNotEmpty ? pln : _l('Elapsed ', '已断食 ') + hms(elS));
        final pl = planById(cur!.planId, cur.goalH);
        tip = ramF
            ? _tip(_l('A quiet day. Nothing to count, nothing to prove.', '平静的一天。无需计算，也无需证明什么。'))
            : _tip(pl.longGoal ? _l('A long fast: sip water, add a pinch of salt if you feel faint, and stop if you feel unwell.', '长时间断食：多喝水，头晕时可加一点点盐，不舒服就停下。') : '', hr: pl.longGoal ? el.floor() : null);
        if (!ramF && pl.longGoal) cardTip = _l('Sip water. Stop if you feel unwell.', '多喝水，不舒服就停下。');
      } else {
        final over = el - goal;
        k = over < 1 / 60 ? _l('Goal reached', '目标达成') : overTxt(over, zh);
        bigSec = (el * 3600).floor();
        alt = _l('Goal ${goal.round()} h', '目标 ${goal.round()} 小时');
        tip = _tip(_l('Extra time isn’t scored, so end whenever you like.', '超出的时间不计分，想什么时候结束都可以。'));
        if (over >= 2 && !cur!.nudged) {
          cur.nudged = true;
          s.save(quiet: true);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) Toast.show(context, _l('You’re well past your goal. Eat when you’re ready; extra time isn’t scored.', '已经超过目标很久了。准备好就可以吃东西，超出的时间不计分。'));
          });
        }
      }
      // a Ramadan fast is not ended by hand: sunset ends it
      act = ramF ? _l('I’m not fasting today', '今天不斋戒') : (_holding ? _l('Keep holding…', '继续按住…') : _l('Hold to end fast', '按住结束断食'));
      // no stages or flame for a fast of faith: Ramadan's, nor a sunset fast after it (0.196.0)
      showNow = !s.care && !ramF && !sunF;
    } else {
      // The eating window has no countdown (Tengbo, 2026-12-03: "a clock countdown during the eating window feels quite
      // pressure"; picked "B · Clock time, moon rests"). The large number is when the next fast starts, a clock time
      // that stands still; how long that is sits small beside the words, in hours and minutes, never seconds.
      k = _l('Next fast', '下次断食');
      bigSec = math.max(0, ((eatLen - eatEl) * 3600).ceil());
      final leftM = (bigSec / 60).ceil();
      alt = _l('in ${hmTxt(leftM, false)}', '${hmTxt(leftM, true)}后');
      clock = clockMs(le!.end! + (eatLen * H).round());
      if (lastSheetFast(s) != null) lastLine = durTxt(hours(le), zh);
      tip = bday ? bdayTip() : _tip(_l('Your next fast can start whenever you’re ready.', '下一次断食可以在你准备好时开始。'));
    }
    final ending = mode == 'fast' && !brk && !chd && !ramF;
    // Ramadan's button: a plain tap, never a hold. Quiet glass, but yellow for "Break the fast"; hidden at night and
    // before a moved first day (nothing to start: the next fast begins at dawn)
    final VoidCallback? ramTap = ramF
        ? _ramOffSheet
        : ramOff
        ? () {
            Haptics.play('medium');
            s.ramBack(now);
          }
        : eidAsk
        ? () => ramEidSheet(context, s, rs.cal)
        : breakAsk
        ? () {
            s.ramBreak(now);
            Haptics.play('success');
            Sounds.play('goal');
            setState(() => _boost++);
          }
        : null;
    final actHidden = rmd && cur == null && ramTap == null && !brk && !chd;
    // after Ramadan (0.196.0, Tengbo picked "A · A quiet second button"): on a Shawwal day or a Monday or Thursday, as
    // the person chose, a quiet "Fast until sunset" under the main button; never during a sunset fast or a break
    final sun0 = rmd || ramF || sunF || brk || chd ? null : s.ramSunnaDay(t);
    final sunLabel = sun0 == null
        ? ''
        : sun0.six
        ? _l('Fast until sunset · Shawwal ${sun0.n + 1} of 6', '斋戒到日落 · 闪瓦勒月 ${sun0.n + 1}/6')
        : (keyToDate(dayKey(t)).weekday == DateTime.monday ? _l('Fast until sunset · Monday', '斋戒到日落 · 周一') : _l('Fast until sunset · Thursday', '斋戒到日落 · 周四'));

    // the timeline
    // a Ramadan day runs from Fajr to iftar, its night from sunset to Fajr; neither end is edited by hand
    final rday = (rmd || ramF) && !rn;
    final a0 = rn ? rp.a0 : (ramF ? cur!.start : (rday && rp != null ? rp.d.dawn : (mode == 'eat' ? le!.end! : (mode == 'fast' ? cur!.start : late ?? t))));
    final a1 = rn
        ? rp.a1
        : (ramF ? cur!.start + (goal * H).round() : (rday && rp != null ? rp.d.iftar : (mode == 'eat' ? le!.end! + (eatLen * H).round() : (mode == 'fast' ? cur!.start + (goal * H).round() : (late ?? t) + (p.fast * H).round()))));
    final n = math.min((rn || rday ? (a1 - a0) / H : (mode == 'eat' ? eatLen : goal)).round(), 36).clamp(1, 36);
    final tt = rn ? ((t - a0) / (a1 - a0)).clamp(0.0, 1.0) : (mode == 'fast' ? math.min(el / goal, 1.0) : (mode == 'eat' ? math.min(eatEl / eatLen, 1.0) : 0.0));
    final edA = (mode == 'fast' || mode == 'eat') && !rday;
    final lineOn = mode != 'idle' || rn;
    final wl = mode == 'eat' ? eatLen : goal;
    final tn = nextTurn(placeHour(sk.pi, a0), sun);
    final evtOn = tn.inH < wl && !rn && !rday;
    final capA = rn ? _l('Sunset', '日落') : (rday ? _l('Fajr', '晨礼') : (mode == 'eat' ? _l('Ended', '结束于') : _l('Start', '开始')));
    final capB = rn ? _l('Fajr', '晨礼') : (rday ? _l('Iftar', '开斋') : (mode == 'eat' ? _l('Next fast', '下次断食') : _l('Finish', '完成')));
    final gA = moonAmt(placeHour(sk.pi, a0), sun) >= .5, gB = moonAmt(placeHour(sk.pi, a1), sun) >= .5;
    // Ramadan mode (0.188.0): the prayers between the arc's ends, named on it; a tap on the arc opens Prayer times
    final prays = <({double t, String label, bool past, bool next})>[];
    var prNext = '';
    if (rmd && (rn || rday) && a1 > a0) {
      final nx = s.prayNext(t);
      prNext = '${prayName(nx.k, zh)} ${clockMs(nx.at)}';
      for (final at in [t - D, t, t + D]) {
        for (final (k, ms) in praySix(s.prayDayAt(at))) {
          final q = (ms - a0) / (a1 - a0);
          if (q > .04 && q < .96) prays.add((t: q, label: prayName(k, zh), past: ms <= t, next: ms == nx.at));
        }
      }
    }

    // streak
    final sf = s.streakFasts, st = s.curStreak(t), cm = s.care;
    // the streak card (and the cheat days it opens) is there from day one, also before a first fast; in Care mode, where it
    // only counts the week and opens nothing, it waits for a first fast
    // no streak card in Ramadan mode: Ramadan days hold the streak, they don't count toward it
    // 轻伴's 节后轻断季: the cream card that counts the season's day stands where the streak card is, and opens what
    // the streak card opens (Tengbo picked "甲 只放小卡" from real-app pictures, 2026-12-10: the moon keeps its size). Not in Care mode: its dots would count days with a fast.
    final spN = cm ? null : (s.springLook(t) ? s.springDay(t) : null), spSe = spN == null ? null : s.springSeason(t);
    final streakOn = (sf.isNotEmpty || !cm) && !rmd && !ramF && spN == null;
    // it opens Your streak and says so: a second line with the cheat days left and a chevron (Tengbo picked 2026-12-01);
    // in Care mode and during time off it only shows the week
    final streakOpen = streakOn && !cm && offA == null;
    final today = dayKey(t), ok = s.freeKeys(t);
    final dots = [for (var i = 6; i >= 0; i--) (status: dayStatus(addDays(today, -i), sf, s.flex.used, ok), today: i == 0)];

    // the hour tick and the goal moment
    if (mode == 'fast') {
      final hr = el.floor();
      if (_lastHour >= 0 && hr > _lastHour && el < goal) Haptics.play('hour');
      _lastHour = hr;
      if (el >= goal && !cur!.reached) {
        cur.reached = true;
        s.save(quiet: true);
        if (!_firstTick || el - goal < .02) {
          Haptics.play('success');
          // the one big sound: the motif blooms (never for a goal first seen later, never past it)
          Sounds.play('goal');
          _boost++;
        }
      }
      // 轻伴's 节后轻断季: under the sun the goal throws gold leaf from behind it, once per goal: at this second, or
      // without a sound the first time Today shows after it (Tengbo picked "到点或之后第一次打开时", 2026-12-23), also when
      // the goal was passed in the everyday look and the season's came later ("如果在目标之后才打开节日主题 就留到打开之后的
      // 第一次", 2026-12-29). Under the moon there is none, and it is not kept for the morning
      if (isChina && el < goal && cur!.gold) {
        cur.gold = false; // the goal was moved further away: it has a moment of its own again
        s.save(quiet: true);
      }
      if (isChina && el >= goal && !cur!.gold && s.springLook(t)) {
        cur.gold = true;
        s.save(quiet: true);
        if (!moonNow) {
          _spBurst++;
          _spLate = el - goal >= .02;
        }
      }
      // the flame lights: once per fast, when fat burning speeds up (12 hours), never on a plan that does not reach it,
      // and never past the goal (a fast first opened after its goal only marks it, quietly)
      if (showNow && flameAt(el, goal) != null && !cur!.lit) {
        cur.lit = true;
        s.save(quiet: true);
        if (el < goal) {
          Haptics.play('light');
          if (!MediaQuery.of(context).disableAnimations) {
            _kindleFrom0 = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _kindleFrom0 = false;
              _kindle.forward(from: 0);
            });
          }
        }
      }
    } else {
      _lastHour = -1;
    }
    _firstTick = false;

    final mq = MediaQuery.of(context);
    final night = sk.sky.id == 'night' || sk.sky.id == 'first' || sk.sky.id == 'evening';
    final w = mq.size.width;
    final bigSize = math.min(80.0, w * .165) * (mq.size.height <= 700 ? 64 / 80 : 1);
    final orbLabel = rn
        ? _l('Tonight’s moon', '今晚的月亮')
        : mode == 'idle'
        ? (sk.moon >= .5 ? _l('The moon', '月亮') : _l('The sun', '太阳'))
        : '${mode == 'eat' ? _l('Last fast: ', '上次断食：') : _l('Fast progress: ', '断食进度：')}${(tgtP * 100).round()}%';
    // the close-up of the moon or the sun keeps the time in view: the stage of the sky, how far in, and Today's own count
    // It opens whenever Today shows a moon or a sun, also with no fast running (Tengbo, 2026-12-04: people whose eating
    // window is over, and people who have never fasted, "shall be allowed to drop by with the moon in bigger scale").
    // The words are Today's own: the plan waiting, or the day off.
    MoonInfo mi;
    if ((mode == 'fast' || mode == 'eat') && !brk && !chd && bigText == null) {
      final inTxt = el < 1 ? _l('${(el * 60).floor()} m in', '已 ${(el * 60).floor()} 分钟') : _l('${el.floor()} h in', '已 ${el.floor()} 小时');
      mi = MoonInfo(
        pill: mode == 'fast' ? '$skyName · $inTxt · ${(math.min(el / goal, 1.0) * 100).floor()}%' : '$skyName · ${_l('Eating window', '进食窗口')}',
        cap: clock != null ? '$k · $alt' : k,
        time: clock ?? hms(bigSec),
        spoken: clock ?? _spoken(bigSec),
      );
    } else {
      mi = MoonInfo(pill: skyName, cap: bigText != null || alt.isEmpty ? k : '$k · $alt', time: clock ?? bigText ?? hms(bigSec), spoken: clock ?? bigText ?? _spoken(bigSec));
    }
    // 轻伴's 节后轻断季: on 元宵 night the close-up shows a full moon with sky lanterns (Tengbo, 2026-12-10)
    if (s.springLanternNight(t, moonNow)) {
      mi = MoonInfo(pill: mi.pill.replaceFirst(skyName, '元宵'), cap: mi.cap, time: mi.time, spoken: mi.spoken, lantern: true, greet: '元宵快乐，月亮圆满。');
    }
    // 轻伴's moon page (0.288.0; Tengbo, 2026-12-21: "如果这个说明清楚了 就不需要剩余时间了"): the pill says the fast in two
    // plain lines with a ring, in hours; since 0.334.0 the pill names the place and the sky's next turn as Today's does
    // with no fast, and the fast is in the small window behind Today's pill (_fastedPeek). Under the moon, since 0.304.0, one sentence for where the fast is, over the
    // 农历 date (Tengbo, 2026-12-23: "可以把时钟去掉 然后换一些 比较激励人的话语", picked "乙 留农历日期"). No clock and no
    // countdown there (lib/ui/moon_still.dart, lib/core/still_words.dart).
    if (isChina) {
      final lu = lunarOf(dayKey(t)), nowD = DateTime.fromMillisecondsSinceEpoch(t);
      final date = '${lu != null ? '${lu.name} · ' : ''}周${const ['一', '二', '三', '四', '五', '六', '日'][nowD.weekday - 1]}';
      final minute = nowD.hour * 60 + nowD.minute;
      // a count of days that goes up by one at each midnight of the phone
      int dayNo(int ms) {
        final d = DateTime.fromMillisecondsSinceEpoch(ms);
        return DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;
      }

      final String say;
      if (mode == 'fast' && !brk && !chd && bigText == null) {
        final began = DateTime.fromMillisecondsSinceEpoch(cur!.start);
        // the day the fast began, so its sentence does not change at midnight
        say = stillSay(
          stillScene(fasting: true, el: math.max(el, 0), goal: goal, hour: nowD.hour, care: s.care),
          dayNo(cur.start),
          morning: began.hour >= 5 && began.hour < 11,
          // never for a long fast: nothing praises going longer
          first: goal < stillLongH && !s.fasts.any((f) => f.ended && isDone(f) && f.goalH + 1e-6 >= goal),
        );
      } else if (mode == 'eat' && !brk && !chd && bigText == null && clock != null) {
        say = stillSay(stillScene(fasting: false, eating: true, lastDone: le == null || isDone(le), care: s.care), dayNo(le?.end ?? t));
      } else {
        say = stillSay(StillScene.rest, dayNo(t));
      }
      mi = MoonInfo(pill: mi.pill, cap: mi.cap, time: mi.time, spoken: mi.spoken, lantern: mi.lantern, greet: mi.greet, still: MoonStill(place: placeWord(s.place, true), turn: '$evZh ${clockH(turnAt)}', say: say, date: date, minute: minute));
    }
    // Bluemoon's close-up keeps its timer (0.340.0; Tengbo, 2026-12-29: "dont add the one sentence on bluemoon when the
    // large moon comes in"): only its pill names the place, as 轻伴's does, since the fast is in the small window behind
    // Today's pill. Ramadan and sunset fasts keep the pill they had.
    if (!isChina && newToday && !rmd && !ramF && !sunF) {
      mi = MoonInfo(pill: mi.pill, cap: mi.cap, time: mi.time, spoken: mi.spoken, spot: (place: placeWord(s.place, zh), turn: '${zh ? evZh : evEn} ${clockH(turnAt)}'));
    }
    if (_moonInfo.value != mi) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _moonInfo.value = mi;
      });
    }
    // A cheat day and time off are the page of every other day (0.343.0; Tengbo, 2027-01-01, of a cheat day at dusk with
    // the small moon, the words on the sky and the streak far below: "这个设计版面有点太空了", picked "乙 一张卡说完"): the
    // moon as large as always and one card where the card stands. The bar over the moon is gone: the card's first line
    // says until when, and the way back is one quiet word at its top right. Ramadan's days keep the page before.
    final offCard = QbToday.offCard && newToday && (brk || chd) && !rmd && !ramF;
    final offBar = (offA != null || chd) && !offCard;
    // 轻伴's Today (0.287.0, Tengbo picked "甲 月亮表盘" after its draft in Figma): while a fast runs the stages float round
    // the moon, the body leads under it and the time is one row; the season's card and the cheat days wait until it ends
    // (lib/ui/today_dial.dart). With no fast there is nothing to count down, so the curve goes and the last fast's line
    // always shows.
    final qb = newToday && mode == 'fast' && !brk && !chd && !rmd && !ramF && !sunF;
    // The pill says how long the fast has run (0.321.0 in 轻伴, Bluemoon too since 0.340.0; in Care mode the card's large
    // line says it), so the middle of the card always says what is left
    final fasted = qb && !s.care ? _fastedTxt(el, zh) : null;
    final qbRest = newToday && !qb && (offCard || (!brk && !chd)) && !rmd && !ramF;
    if (qbRest && !offCard && lastLine != null) tip = (txt: '', quiet: true);
    final chEnd = offCard && chd ? _cheatEnd(t) : null;
    // 轻伴 with no fast (0.289.0; Tengbo, 2026-12-22, picked "丙 一张卡，圆点在卡里"): the moon is as large as while a
    // fast runs and one card stands where the fasting card stands, with the season's days or the week inside it
    // (QbRest in lib/ui/today_dial.dart). [qbL]: the page is laid out the same with a fast and without one.
    final qbCard = qbRest && mode != 'fast', qbL = qb || qbCard;
    // 轻伴's light and depth (0.295.0, lib/ui/qb_light.dart); not with Increase Contrast
    final lux = QbLight.on(context);
    // 轻伴 on some winter nights (0.342.0): an aurora, whether a fast runs or not (lib/ui/aurora.dart)
    final aurora = QbAurora.on && lux && qbL && s.aurora(t) ? QbSky.show(c.stars, c.paper) : 0.0;
    final bandOn = (spN != null && spSe != null) || streakOn;

    // first-time hints: one at a time, each until it is done, the next on the next visit (Tengbo picked A, 2026-12-04)
    final hint = _hintNow(mode, brk || chd || offBar || rmd || ramF, showNow);
    final reduceM = mq.disableAnimations, calmGlow = s.care || reduceM;
    final upShow = !_upWait; // step 2 waits for "Fast started" at the top to go
    final glowOn = hint == 'start' && !s.glowSeen;
    if (glowOn) _wordsVisit ??= s.visitAt;
    final words = hint == 'start' && _wordsVisit == s.visitAt;
    final navBottom = math.max(mq.padding.top, 14.0) + 48;
    final discR = _rects['disc'], planR = _rects['plan'], upR = _rects['up'];
    final planTipW = math.min(244.0, w - 32), skyTipW = math.min(290.0, w - 32);
    final city = placeName(s.place, zh);
    final skyTipT = sun.polar != null ? city : '${_l('Sunrise', '日出')} ${clockH(sun.rise)} · ${_l('Sunset', '日落')} ${clockH(sun.set)}';
    final skyTipM = city.isEmpty
        ? _l('Your moon and sun follow this sky.', '月亮和太阳跟着这片天空走。')
        : _l('Today in $city. Your moon and sun follow this sky.', '月亮和太阳，跟着$city今天的天空走。');
    if (hint == 'pull' || hint == 'plan' || hint == 'body') {
      WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        systemNavigationBarColor: const Color(0x00000000),
        systemNavigationBarContrastEnforced: false,
        statusBarIconBrightness: c.dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: c.dark ? Brightness.dark : Brightness.light,
        systemNavigationBarIconBrightness: c.dark ? Brightness.light : Brightness.dark,
      ),
      child: DefaultTextStyle(
        style: TextStyle(fontFamily: kFont, color: c.ink, fontSize: 17, letterSpacing: -.37, height: 1.3),
        child: LayoutBuilder(
          builder: (context, box) {
            final top = math.max(mq.padding.top, 14.0), bottom = tabBarRoom(mq) + 12;
            final trackW = w - 32, trackH = 64 * trackW / 342;
            final fixed0 = top + 48 + (offBar ? 52 : 0) + 6 + 4 + 20 + bigSize + 6 + 48 + 12 + trackH + 48 + (streakOn ? (streakOpen ? 70 : 60) : 0) + (spN != null ? 74 : 0) + 14 + (hint == 'body' || words ? 48 : 0) + 54 + (sun0 != null ? 62 : 0) + (late != null ? 52 : 0) + bottom;
            // 轻伴 while fasting: the disc, its stages round it, the body's lines and the times row (no big number, no curve, no card)
            final fixed = qb
                ? top + 48 + (offBar ? 52 : 0) + 6 + 2 * QbToday.pad + QbToday.air + 4 + QbToday.bodyH + QbToday.timesH + QbToday.cardPad + 14 + (hint == 'body' || words ? 48 : 0) + 54 + bottom
                : (qbCard
                    // 轻伴 with no fast: the same sum, the card as tall as the fasting one (shorter where it has no lower row)
                    ? top + 48 + (offBar ? 52 : 0) + 6 + 2 * QbToday.pad + QbToday.air + 4 + QbToday.bodyH + (bandOn ? QbToday.timesH + QbToday.cardPad : QbToday.cardBare) + 14 + (hint == 'body' || words ? 48 : 0) + 54 + (sun0 != null ? 62 : 0) + (late != null ? 52 : 0) + bottom
                    : (qbRest ? fixed0 - 12 - trackH - 48 + 8 : fixed0));
            // 轻伴's moon grows with the phone, as far as its stages still fit beside it
            final dMax = qbL ? math.min(QbToday.discMax, w - 2 * QbToday.pad - 12) : 236.0;
            final ds = ((box.maxHeight - fixed) / dMax).clamp(.4, 1.0);
            final discSize = dMax * ds;
            final discTop = top + 48 + (offBar ? 52 : 0) + 6;
            // where the stars leave room for the disc, and whether the sky is 轻伴's own
            final starAt = qbL
                ? Offset(w / 2, discTop + ((box.maxHeight - fixed - discSize).clamp(0, 1e9) + QbToday.air) / 2 + QbToday.pad + discSize / 2)
                : Offset(w / 2, discTop + (box.maxHeight - fixed - discSize).clamp(0, 1e9) * 2 / 9 + discSize / 2);
            // the real stars (0.294.0 in 轻伴; Bluemoon too since 0.297.0, Tengbo 2026-12-22: "在轻伴上我们更新了月亮后面的星空
            // 我想把这个星空也更新到bluemoon 上")
            final qbSky = QbSky.real;
            // where the sky ends, and the open sky a finger may rest on for the figures' lines (0.300.0): under the bar,
            // above the card, off the moon. A seal takes its own touch first, and a tap anywhere is what it was
            final skyFloor = qbL ? starAt.dy + discSize / 2 + QbToday.pad : 322.0, skyDiscR = qbL ? discSize * 95 / 236 : 95 * ds;
            // the card is glass (0.336.0): the sky is deeper by so much and the stars go on behind it; the open sky,
            // with the figures' lines and the finger's hold, ends where it did
            final starFloor = skyFloor + (qbL && lux && QbLight.lift && QbGlass.at(c) ? QbGlass.under : 0);
            // the season's seal with the lunar date stands in the sky on 轻伴's paper
            final skySeal = [if (qbL && c.paper && lunarOf(dayKey(t)) != null) Rect.fromLTWH(w - 46, starAt.dy - discSize / 2 - QbToday.pad - 2, 34, 84)];
            // 轻伴's seals round the moon, where they rest
            final skySpots = [
              if (qb && showNow)
                for (final g in QbToday.spots(discSize, QbToday.stages(el, goal), el < goal ? (el / goal).clamp(0.0, 1.0) : null)) Rect.fromCircle(center: starAt + g.at, radius: g.state == 2 ? 24 : 14),
            ];
            bool openSky(Offset global) {
              final box = _stackKey.currentContext?.findRenderObject();
              if (!qbSky || !QbSky.lines || box is! RenderBox || QbSky.show(c.stars, c.paper) <= .01) return false;
              final p = box.globalToLocal(global);
              return p.dy > navBottom + 4 && p.dy < skyFloor && (p - starAt).distance > skyDiscR + 6;
            }

            return GestureDetector(
              key: const ValueKey('todayPull'),
              behavior: HitTestBehavior.translucent,
              // the moon's button and the "Your body now" line already say what these open
              excludeFromSemantics: true,
              onVerticalDragStart: _vStart,
              onVerticalDragUpdate: _vMove,
              onVerticalDragEnd: (d) => _vEnd(d.primaryVelocity ?? 0),
              onVerticalDragCancel: () => _vEnd(0),
              child: RawGestureDetector(
              behavior: HitTestBehavior.translucent,
              excludeFromSemantics: true,
              gestures: {
                SkyHoldRecognizer: GestureRecognizerFactoryWithHandlers<SkyHoldRecognizer>(() => SkyHoldRecognizer(allow: openSky), (r) {
                  r
                    ..allow = openSky
                    ..onLongPressStart = ((_) => _skyHeld.value = true)
                    ..onLongPressEnd = ((_) => _skyHeld.value = false)
                    ..onLongPressCancel = (() => _skyHeld.value = false);
                }),
              },
              child: Stack(
              key: _stackKey,
              children: [
                // the sky, top to horizon (lib/ui/sky.dart)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: c.gradient,
                    ),
                  ),
                ),
                if (aurora > .01)
                  Positioned.fill(
                    child: QbAuroraSky(key: const ValueKey('aurora'), opacity: aurora, disc: starAt, r: discSize * 84 / 236, foot: QbAurora.foot(starAt.dy, discSize * 84 / 236), floor: skyFloor, spot: TodayScreen.orbSpot),
                  ),
                // 轻伴 (0.295.0; Tengbo picked "甲 月光（淡）"): the moon lights the sky round it, and the sky has a fine
                // grain (lib/ui/qb_light.dart). Over the sky's colours, under the stars; as strong as the disc is lit
                if (lux) ...qbSkyLight(context, c, starAt, discSize * 84 / 236, tgtP, sun: !moonNow, spot: TodayScreen.orbSpot),
                // 轻伴 by day (0.298.0; Tengbo picked "平日用甲，过年纸面加洒金"): the sun's light breathes, and the season's
                // paper was flecked with gold leaf (switched off in 0.302.0, QbDay.leaf; lib/ui/qb_day.dart). The gold ends
                // where the stars do
                if (lux && (QbDay.breath || QbDay.leaf))
                  Positioned.fill(
                    child: QbDaySky(c: c, disc: starAt, r: discSize * 84 / 236, lit: tgtP, floor: qbL ? starAt.dy + discSize / 2 + QbToday.pad : 322, sun: !moonNow, spot: TodayScreen.orbSpot),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  // 轻伴's own sky reaches down to the card, Bluemoon's stars keep to the top of the screen
                  height: qbSky && newToday ? box.maxHeight : 420,
                  // 轻伴's moon stands lower and is larger than the disc these stars were set round (0.287.0), so a few
                  // showed on its dark side: the stars leave room for the moon where it stands
                  // and they lie far behind it: as the phone leans they go the other way, a few points (0.290.0)
                  child: AnimatedBuilder(
                    animation: _qbMotion,
                    builder: (_, child) => Transform.translate(offset: qb ? _qbMotion.lean * -4 : Offset.zero, child: child),
                    // 轻伴 at night (0.294.0; Tengbo picked "丙 头顶真实的星"): the real stars over her city, twinkling
                    // (lib/ui/qb_stars.dart). They end where the dial does; on a page laid out the old way (a break, a
                    // cheat day) where the old stars ended, 322 points down, clear of the words under the disc
                    child: qbSky
                        ? QbStars(
                            opacity: QbSky.show(c.stars, c.paper),
                            disc: starAt,
                            discR: skyDiscR,
                            floor: starFloor,
                            open: starFloor > skyFloor ? skyFloor : null,
                            lat: sk.pi.lat,
                            lon: sk.pi.lon,
                            ms: t,
                            warm: c.paper,
                            zh: zh,
                            held: _skyHeld,
                            // no name on the bar, on the season's seal, or among 轻伴's seals round the moon, and no line through a seal
                            keep: [Rect.fromLTRB(0, 0, w, navBottom + 4), ...skySeal, ...skySpots],
                            gaps: [
                              for (final r in skySeal) RRect.fromRectAndRadius(r, const Radius.circular(6)),
                              for (final r in skySpots) RRect.fromRectAndRadius(r, Radius.circular(r.width / 2)),
                            ],
                            nameR: qb ? discSize / 2 + QbToday.pad + 4 : null,
                          )
                        : CustomPaint(
                            key: const ValueKey('stars'),
                            painter: StarsPainter(c.stars, starAt, qbL ? discSize * 95 / 236 : 95 * ds),
                          ),
                  ),
                ),
                // 轻伴's 节后轻断季 (0.303.0): the fireworks of a Start under the moon and the gold leaf of a goal under
                // the sun, behind the disc and the seals and above the card (lib/ui/spring_moment.dart). It is there in the
                // everyday look too, empty, so that a look turned on after the goal finds it in place and its gold flies
                if (isChina)
                  Positioned.fill(
                    child: SpringMomentLayer(on: c.paper, fire: _spFire, burst: _spBurst, late: _spLate, disc: starAt, r: discSize * 84 / 236, floor: skyFloor, gaps: [...skySeal, ...skySpots]),
                  ),
                Padding(
                  padding: EdgeInsets.only(top: top, bottom: bottom),
                  child: Column(
                    children: [
                      _nav(c, moonNow, skyName, skyTxt, chip, zh, plan: !rmd && !ramF, place: navPlace, fasted: fasted),
                      if (offBar) _offBar(c, offA, chd, t),
                      // 轻伴 (0.288.0, and with no fast since 0.289.0): what room is left goes evenly above and below the
                      // moon, and the card sits on the button
                      Spacer(flex: qbL ? 1 : 4),
                      Padding(
                        // 轻伴's dial: the stack is the disc and the room its stages take, so each seal can take a tap
                        padding: const EdgeInsets.only(top: 6),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            if (qb)
                              Positioned(
                                left: 0,
                                top: 0,
                                width: discSize + 2 * QbToday.pad,
                                height: discSize + 2 * QbToday.pad,
                                child: IgnorePointer(
                                  child: ExcludeSemantics(
                                    child: QbDialView(c: c, box: discSize, stages: showNow ? QbToday.stages(el, goal) : const [], edge: el < goal ? (el / goal).clamp(0.0, 1.0) : null, motion: _qbMotion),
                                  ),
                                ),
                              ),
                            Padding(
                              padding: EdgeInsets.all(qbL ? QbToday.pad : 0),
                              child: KeyedSubtree(
                              key: TodayScreen.orbSpot,
                              child: Orb(
                                key: const ValueKey('orb'),
                                size: discSize,
                                p: tgtP,
                                // the light lies as the fast left it: nothing wanes on Today (a Ramadan night's real moon can)
                                moon: rn ? 1 : sk.moon,
                                night: night,
                                real: rn,
                                wane: rn && mph > math.pi,
                                full: mode == 'fast' && el >= goal,
                                boost: _boost,
                                label: orbLabel,
                                closeUp: _moonInfo,
                                ink: c.paper,
                                soft: qb,
                              ),
                              ),
                            ),
                            // 轻伴's 节后轻断季: a small seal with the 农历 date at the disc's right, like a painter's mark, and
                            // under it a solid 「福」 seal (0.302.0)
                            if (c.paper && lunarOf(dayKey(t)) != null)
                              Positioned(
                                left: qbL ? QbToday.pad + discSize / 2 + w / 2 - 16 - 26 : discSize + 10,
                                top: qbL ? 0 : 2,
                                child: Column(mainAxisSize: MainAxisSize.min, children: [SpringSeal(lunarOf(dayKey(t))!.name), const SizedBox(height: 5), const SpringFu()]),
                              ),
                            // each stage's seal opens its own page of 身体此刻 (0.288.0; Tengbo, 2026-12-21: "点那个印记的时候
                            // 弹窗可以看到完整信息"): 44 pt round the seal, above the moon's own tap. Since 0.290.0 a seal can
                            // also be held, to read its stage in the card, and dragged round the moon
                            if (qb && showNow)
                              Positioned(
                                left: 0,
                                top: 0,
                                width: discSize + 2 * QbToday.pad,
                                height: discSize + 2 * QbToday.pad,
                                child: QbSeals(
                                  box: discSize,
                                  stages: QbToday.stages(el, goal),
                                  edge: el < goal ? (el / goal).clamp(0.0, 1.0) : null,
                                  motion: _qbMotion,
                                  onOpen: (id) => nowSheet(context, s, at: id),
                                  onPeek: (id) => setState(() => _qbPeek = id),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Spacer(flex: qbL ? 1 : 2),
                      // 轻伴 (0.288.0, Tengbo: "太空了"): the body's lines and the row of times share one card, so the page is
                      // two things, the moon and what it means
                      if (qb)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: QbLift(c: c, kind: QbLiftKind.card, radius: 26, blur: true, child: Container(
                          key: const ValueKey('qbCard'),
                          padding: const EdgeInsets.only(top: 14, bottom: 12),
                          decoration: QbToday.card(c, lit: lux && QbLight.lift),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: QbBody(
                            c: c,
                            el: el,
                            goal: goal,
                            start: cur!.start,
                            stages: showNow,
                            note: tip.quiet || el >= goal ? null : (cardTip ?? tip.txt),
                            // no flame past the goal (the rule of 0.139.0: nothing past the goal), as on the page before
                            flame: showNow && el < goal && flameAt(el, goal) != null
                                ? AnimatedBuilder(animation: _kindle, builder: (context, _) => Flame(key: const ValueKey('bodyFlame'), size: 26, box: 30, scale: _kScale(_kv), glow: _kGlow(_kv)))
                                : null,
                            onTap: showNow ? () => nowSheet(context, s) : null,
                            peek: showNow ? _qbPeek : null,
                            at: t,
                          ),
                        ),
                        cardLine(c),
                        QbTimes(
                          c: c,
                          a: clockMs(a0),
                          b: clockMs(a1),
                          gA: gA,
                          gB: gB,
                          midCap: el >= goal ? _l('Over by', '已超出') : _l('Left', '还剩'),
                          mid: el >= goal ? hmTxt(((el - goal) * 60).floor(), zh) : hmTxt(((goal - el) * 60).ceil(), zh),
                          onEdit: () => startEdit(context, s),
                        ),
                          ]),
                        )))
                      else if (qbCard)
                        QbRest(
                          c: c,
                          // the eating window: how long until the next fast sits small beside the words, never seconds
                          // a cheat day says until when, as the bar over the moon did until 0.343.0: 中文 beside its name
                          // (弹性日 · 到今晚 19:00 over 休息); English has no room for both beside "Take back", so the
                          // time stands alone over the day's name ("Until tonight 19:00" over "Cheat day")
                          label: offCard
                              ? (chEnd != null ? _l('Until ${nearTxt(chEnd, t, false)}', '$k · 到${nearTxt(chEnd, t, true)}') : k)
                              : (mode == 'eat' && alt.isNotEmpty ? '$k · $alt' : k),
                          big: offCard ? (chEnd != null && !zh ? k : (bigText ?? '')) : (clock ?? '${p.fast}'),
                          unit: offCard || clock != null ? null : _l(p.fast == 1 ? 'hour' : 'hours', '小时'),
                          action: !offCard ? null : (offA != null ? _l('End break', '结束休息') : _l('Take back', '收回')),
                          onAction: !offCard ? null : () => offA != null ? timeOffSheet(context, s) : cheatSheet(context, s, this),
                          line: restLine ?? (tip.txt.endsWith('。') || tip.txt.endsWith('.') ? tip.txt.substring(0, tip.txt.length - 1) : tip.txt),
                          last: offCard ? null : lastLine,
                          onLast: () => lastFastSheet(context, s),
                          band: spN != null && spSe != null
                              ? _spring(spN, spSe, sf, st, dots, offA == null, sf.isEmpty, bare: true, said: chEnd != null)
                              : (streakOn ? _streak(c, st, cm, dots, offA != null, sf.isEmpty, bare: true, said: chEnd != null) : null),
                        )
                      else
                        _read(c, k, alt, bigText, bigSec, set, greet, bigSize, tip, showNow && tip.quiet, el, cur, last: tip.quiet ? lastLine : null, clock: clock),
                      if (!qb && !qbRest) _track(
                        c,
                        n,
                        tt,
                        lineOn,
                        evtOn ? tn.inH / wl : null,
                        (tn.k == 'rise' ? _l('Sunrise ', '日出 ') : _l('Sunset ', '日落 ')) + clockH(tn.at),
                        capA,
                        capB,
                        gA,
                        gB,
                        edA || rday || rn || late != null ? clockMs(a0) : _l('Now', '现在'),
                        clockMs(a1),
                        edA,
                        mode,
                        brk || chd,
                        showNow ? stageMarks(el, goal) : const [],
                        prays: prays,
                        prNext: prNext,
                      ),
                      if (!qbL && spN != null && spSe != null) _spring(spN, spSe, sf, st, dots, offA == null, sf.isEmpty),
                      if (!qbL && streakOn) _streak(c, st, cm, dots, offA != null, sf.isEmpty),
                      if (!qbL) const Spacer(flex: 6),
                      ConstrainedBox(constraints: const BoxConstraints(minHeight: 14)),
                      // step 2: "See how your body is doing", in room of its own above the button (the disc gives way on small phones)
                      // the first open: what Start fast is for, while the ring flashes (Tengbo, 2026-12-05)
                      if (words) ...[
                        SizedBox(
                          height: 40,
                          child: AnimatedOpacity(
                            opacity: glowOn ? 1 : 0,
                            duration: Duration(milliseconds: reduceM ? 0 : 600),
                            child: HintWords(key: const ValueKey('hintWords'), c: c, text: _l('Your healthier life starts here', '更健康的生活，从这里开始')),
                          ),
                        ),
                        const SizedBox(height: 8), // clear of the ring, which sits 8 pt outside the button
                      ],
                      if (hint == 'body') ...[
                        SizedBox(
                          key: _upKey,
                          height: 44,
                          child: AnimatedOpacity(
                            opacity: upShow ? 1 : 0,
                            duration: Duration(milliseconds: reduceM ? 0 : 450),
                            child: PullLabel(key: const ValueKey('hintUp'), c: c, up: true, text: _l('See how your body is doing', '上拉看身体状况'), onTap: () => nowSheet(context, s)),
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                      HintGlow(
                        on: glowOn,
                        calm: calmGlow,
                        ink: c.ink,
                        onDone: () => setState(() {
                          s.glowSeen = true;
                          s.save(quiet: true);
                        }),
                        child: Visibility(
                          visible: !actHidden,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: _actButton(c, act, ending, brk || chd, tap: ramTap, quiet: ramTap != null && !breakAsk, dim: chd),
                        )),
                      if (late != null) ...[
                        const SizedBox(height: 8),
                        _nowInstead(c),
                      ],
                      if (sun0 != null) ...[
                        const SizedBox(height: 8),
                        _sunnaButton(c, sunLabel, _l('From dawn, ${clockMs(sun0.d.dawn)}, to sunset, ${clockMs(sun0.d.iftar)}.', '从黎明 ${clockMs(sun0.d.dawn)} 到日落 ${clockMs(sun0.d.iftar)}。')),
                      ],
                    ],
                  ),
                ),
                // step 3: pull the moon (or the sun) down
                if (hint == 'pull') ...[
                  if (!reduceM && discR != null)
                    Positioned.fill(
                      child: PullDemo(key: const ValueKey('demoDown'), up: false, night: c.dark, from: Offset(w / 2, navBottom + 8 + 44 + 2), to: Offset(w / 2, discR.top + discR.height * .42), disc: discR),
                    ),
                  Positioned(
                    left: 16,
                    right: 16,
                    top: navBottom + 8,
                    child: Center(
                      child: PullLabel(
                        key: const ValueKey('hintDown'),
                        c: c,
                        up: false,
                        text: moonNow ? _l('Pull down for the moon', '下拉看月亮') : _l('Pull down for the sun', '下拉看太阳'),
                        onTap: () => _orb?.open(),
                      ),
                    ),
                  ),
                ],
                if (hint == 'body' && upShow && !reduceM && upR != null)
                  Positioned.fill(child: PullDemo(key: const ValueKey('demoUp'), up: true, night: c.dark, from: Offset(w / 2, upR.top + 6), to: Offset(w / 2, upR.top - 96))),
                // steps 4 and 5: Apple's tip under the plan, then under the sky pill
                if (hint == 'plan')
                  Positioned(
                    right: 16,
                    top: navBottom + 4,
                    width: planTipW,
                    child: HintTip(
                      key: const ValueKey('hintPlan'),
                      c: c,
                      title: _l('Your plan', '你的计划'),
                      message: _l('Tap here to change the hours any time.', '随时点这里调整时长。'),
                      arrowX: planR != null ? planR.center.dx - (w - 16 - planTipW) : planTipW - 31,
                      onTap: () => planSheet(context, s, this),
                      onClose: () => setState(() => s.hintDo('plan')),
                    ),
                  ),
                // its arrow points at the place and the next turn, which 轻伴's pill has only with no fast
                if (hint == 'sky' && fasted == null)
                  Positioned(
                    left: 16,
                    top: navBottom + 4,
                    width: skyTipW,
                    child: HintTip(
                      key: const ValueKey('hintSky'),
                      c: c,
                      title: skyTipT,
                      message: skyTipM,
                      arrowX: 22,
                      onTap: () => skySheet(context, s),
                      onClose: () => setState(() => s.hintDo('sky')),
                    ),
                  ),
              ],
              ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Which first-time hint shows now, if any. Decides once, on the first look after setup, whether this person gets
  /// them at all (someone with no fasts), and turns them off if fasts arrive before the first Start (a backup, an import).
  String? _hintNow(String mode, bool rest, bool showNow) {
    if (!s.onboarded) return null;
    if (s.hintsOn == null) {
      s.hintsOn = s.fasts.isEmpty && s.cur == null;
      s.save(quiet: true);
    } else if (s.hintsOn == true && !s.hintsDone.contains('start') && (s.fasts.isNotEmpty || s.cur != null)) {
      s.hintsOn = false;
      s.save(quiet: true);
    }
    if (s.hintsOn != true || rest) return null;
    for (final id in Store.hintOrder) {
      if (s.hintsDone.contains(id)) continue;
      switch (id) {
        case 'start':
          return mode == 'idle' && s.cur == null ? id : null;
        case 'body':
          // right after Start, in the same visit; Care mode has no "Your body now", and with no fast it waits for one
          if (s.care) {
            s.hintDo(id);
            continue;
          }
          if (showNow) return id;
          continue;
        default:
          if (s.visitAt <= s.hintsAt) return null; // the next one waits for the next visit
          if (id == 'pull' && !_orbOpens) {
            // the moon's own state can't be read while Today is built: look once it is drawn
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final o = _orb?.opens ?? false;
              if (mounted && o != _orbOpens) setState(() => _orbOpens = o);
            });
            return null;
          }
          return id;
      }
    }
    return null;
  }

  /// Where the moon, the plan and step 2's label were drawn, for the hints that point at them.
  void _measure() {
    if (!mounted) return;
    final st = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (st == null || !st.hasSize) return;
    Rect? r(BuildContext? cx) {
      final b = cx?.findRenderObject() as RenderBox?;
      if (b == null || !b.attached || !b.hasSize) return null;
      return b.localToGlobal(Offset.zero, ancestor: st) & b.size;
    }

    final d = r(TodayScreen.orbSpot.currentContext), p = r(_planKey.currentContext), u = r(_upKey.currentContext);
    final m = <String, Rect>{'disc': ?d, 'plan': ?p, 'up': ?u};
    if (!mapEquals(m, _rects)) setState(() => _rects = m);
  }

  // ---------- Ramadan (0.186.0, design B) ----------
  /// The chip names the day ("Day 13"), and after sunset the night that has begun ("Night 14"): a Hijri day starts at
  /// sunset. Never "of 30": the month may have 29 days. Until the person answers on day 29, Eid is only expected.
  String _ramChip(int t, ({RamPhase ph, int a0, int a1, RamDay d})? rp) {
    final ss = s.ramSeasonOf(dayKey(t));
    if (ss == null || rp == null) return _l('Ramadan', '斋月');
    final n = ss.n;
    if (t >= rp.d.iftar) {
      if (n < ss.days) return _l('Night ${n + 1}', '第 ${n + 1} 夜');
      return n == 29 && !s.ramAdj.eid.containsKey(ss.cal) ? _l('Eid night?', '开斋节之夜？') : _l('Eid night', '开斋节之夜');
    }
    return t < rp.d.dawn ? _l('Night $n', '第 $n 夜') : _l('Day $n', '第 $n 天');
  }

  /// The small line by the countdown: the next prayer, unless the big line already names it (Fajr ends suhoor, Maghrib
  /// is iftar).
  String _prayLine(int t) {
    final n = s.prayNext(t);
    if (n.k == 'fajr' || n.k == 'maghrib') return '';
    final nm = prayNames[n.k]!;
    return _l('Next: ${nm.$1} ', '下一次：${nm.$2} ') + clockMs(n.at);
  }

  /// "I'm not fasting today": no reason asked, only the date is kept, and only the person sees it.
  void _ramOffSheet() {
    Haptics.play('light');
    showSheet(context, (c) {
      String l(String en, String z) => Lang.of(c) ? z : en;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetHead(l('Not fasting today?', '今天不斋戒？'), lede: l('No reason needed. The day joins your days to make up, and only you see it.', '不需要理由。这一天会记入待补天数，只有你能看到。')),
        Btn(l('Not fasting today', '今天不斋戒'), key: const ValueKey('ramOffGo'), onTap: () {
          Navigator.of(c).pop();
          s.ramOffGo(now);
          Haptics.play('medium');
        }),
        Btn(l('Keep fasting', '继续斋戒'), sec: true, onTap: () => Navigator.of(c).pop()),
      ]);
    });
  }

  /// How long a fast has run, in whole hours (minutes in its first hour): what Today's pill says.
  static String _fastedTxt(double el, bool zh) {
    final m = math.max(0, (el * 60).floor()), h = el.floor();
    return el < 1 ? (zh ? '已断食 $m 分钟' : 'Fasted $m m') : (zh ? '已断食 $h 小时' : 'Fasted $h h');
  }

  /// The fast as the small window behind the pill says it (lib/ui/fasted_window.dart): to the minute, and how much of the
  /// goal that is, "Goal reached" from the goal on. Null with no fast.
  Fasted? _fastedPeek() {
    final cur = s.cur;
    if (cur == null) return null;
    final el = math.max(0.0, (Now.ms() - cur.start) / H), min = (el * 60).floor(), done = el >= cur.goalH;
    final zh = isChina || Lang.of(context), pc = (el / cur.goalH * 100).floor();
    return (
      head: _fastedTxt(el, zh),
      top: min < 60 ? _fastedTxt(el, zh) : '${zh ? '已断食' : 'Fasted'} ${hmTxt(min, zh)}',
      sub: done ? (zh ? '已达成' : 'Goal reached') : (zh ? '已完成 $pc%' : '$pc% done'),
      p: done ? 1.0 : el / cur.goalH,
    );
  }

  void _openFasted(SkyTheme c, Widget glyph) {
    Rect? at(GlobalKey key) {
      final b = key.currentContext?.findRenderObject() as RenderBox?;
      return b == null || !b.hasSize ? null : MatrixUtils.transformRect(b.getTransformTo(null), Offset.zero & b.size);
    }

    final pane = at(_pillKey), small = at(_glyphKey), words = at(_hoursKey), plan = at(_planKey);
    if (pane == null || small == null || words == null || _peeking.value || _fastedPeek() == null) return;
    Haptics.play('light');
    _peeking.value = true;
    showFasted(
      context,
      from: (pane: pane, glyph: small, words: words),
      right: plan == null ? double.infinity : plan.left - 8,
      c: c,
      glyph: glyph,
      type: DefaultTextStyle.of(_hoursKey.currentContext!).style,
      read: _fastedPeek,
      gone: () {
        if (mounted) _peeking.value = false;
      },
    );
  }

  /// The bar over the sky: what the sky is and its next turn on the left, the plan on the right. With [place] the
  /// left pill names the place instead of the sky, or the turn alone where the place has no name, and shows no info sign.
  ///
  /// With [fasted] (while a fast runs; 0.321.0, in Bluemoon since 0.340.0) the pill says only how long she has fasted, in whole hours (Tengbo,
  /// 2026-12-27: "最好能让人知道 就是已经断了多少时间"). The place and the turn stood under it in small letters until 0.331.0
  /// (Tengbo, 2026-12-28: "有点太拥挤了 还是把下面的location和日出日落给去掉吧"); a tap opens the pill
  /// into a small window that says it to the minute with the share of the goal (0.334.0, [_openFasted]); the place and both
  /// times are behind the pill of the close-up.
  Widget _nav(SkyTheme c, bool moonNow, String skyName, String skyTxt, String chip, bool zh, {bool plan = true, String? place, String? fasted}) {
    final name = place ?? skyName;
    final glyph = SkyGlyph(moon: moonNow, rim: c.rim, glow: true, ink: c.paper);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Semantics(
              button: true,
              label: '${fasted ?? '${name.isEmpty ? '' : '$name, '}$skyTxt'}. ${fasted != null ? _l('Opens your progress.', '打开进度。') : _l('Opens an explanation.', '打开说明。')}',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => fasted != null ? _openFasted(c, glyph) : skySheet(context, s),
                // while its window is open the pill steps aside, so there is only ever one
                child: ValueListenableBuilder(valueListenable: _peeking, builder: (context, open, pill) => Visibility.maintain(key: _pillKey, visible: !open, child: pill!), child: QbLift(c: c, kind: QbLiftKind.pill, child: Glass(
                  key: const ValueKey('navSky'),
                  color: c.glass,
                  radius: BorderRadius.circular(999),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: EdgeInsets.fromLTRB(11, 0, place == null ? 12 : 14, 0),
                    child: LayoutBuilder(
                      builder: (context, box) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        KeyedSubtree(key: _glyphKey, child: glyph),
                        const SizedBox(width: 8),
                        if (fasted != null)
                          // with large text beside the plan the line shrinks rather than lose its hours
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: KeyedSubtree(
                                key: _hoursKey,
                                child: Text(
                                  fasted,
                                  key: const ValueKey('navFasted'),
                                  maxLines: 1,
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink, height: 1.2, fontFeatures: const [FontFeature.tabularFigures()]),
                                ),
                              ),
                            ),
                          )
                        else ...[
                        // the name never takes the room the times need (a second Flexible would split the space in half),
                        // and on a narrow phone it gives way too: 71 pt is the glyph, the dot, the info icon and the gaps
                        // (49 without the icon)
                        if (name.isNotEmpty) ...[
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: math.max(0, math.min(120, box.maxWidth - (place == null ? 71 : 49)))),
                            child: Text(
                              name,
                              key: const ValueKey('navName'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink, height: 1.2),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 3,
                            height: 3,
                            decoration: BoxDecoration(color: c.ink2, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            skyTxt,
                            key: const ValueKey('navTurn'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: c.ink2, height: 1.2, letterSpacing: -.1),
                          ),
                        ),
                        if (place == null) ...[
                          const SizedBox(width: 6),
                          LineIcon(Ph.cn(Ph.info, LineIcon.info), key: const ValueKey('navInfo'), size: 16, stroke: 1.8, color: c.ink2),
                        ],
                        ],
                      ],
                    ),
                    ),
                  ),
                ))),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Semantics(
            button: plan,
            label: plan ? _l('Plan $chip', '计划 $chip') : chip,
            excludeSemantics: true,
            child: GestureDetector(
              // in Ramadan the chip names the day; there is no plan to change
              onTap: plan
                  ? () {
                      Haptics.play('light');
                      planSheet(context, s, this);
                    }
                  : null,
              child: KeyedSubtree(
                key: _planKey,
                child: QbLift(c: c, kind: QbLiftKind.pill, child: Glass(
                key: const ValueKey('navPlan'),
                color: c.glass,
                radius: BorderRadius.circular(999),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        chip,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.ink),
                      ),
                      if (plan) ...[
                        const SizedBox(width: 4),
                        LineIcon(LineIcon.chevDown, size: 10, box: 12, stroke: 2.4, color: c.ink),
                      ],
                    ],
                  ),
                ),
              )),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The hour fasting starts again on a cheat day, when a planned fast was skipped for it; null when it is just the day.
  int? _cheatEnd(int t) {
    final span = s.cheatToday(t) ? s.cheatSpan(dayKey(t)) : s.cheatSpan(addDays(dayKey(t), 1));
    return span != null && t < span.b ? span.b : null;
  }

  Widget _offBar(SkyTheme c, TimeOff? offA, bool chd, int t) {
    final String main, action;
    if (offA != null) {
      final dn = math.min(offDayNo(offA, t), offA.days);
      main = offA.kind == 'travel' ? _l('Travelling · day $dn of ${offA.days}', '旅行中 · 第 $dn 天，共 ${offA.days} 天') : _l('Resting · day $dn of ${offA.days}', '休养中 · 第 $dn 天，共 ${offA.days} 天');
      action = _l('End break', '结束休息');
    } else {
      // until the hour fasting starts again, when a planned fast was skipped for it; else just the day
      final end = _cheatEnd(t);
      main = end != null ? _l('Cheat day until ${nearTxt(end, t, false)}', '弹性日到${nearTxt(end, t, true)}') : _l('Cheat day today', '今天是弹性日');
      action = _l('Take back', '收回');
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: GestureDetector(
        onTap: () => offA != null ? timeOffSheet(context, s) : cheatSheet(context, s, this),
        child: QbLift(c: c, kind: QbLiftKind.pill, child: Glass(
          color: c.glass,
          radius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    main,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.ink),
                  ),
                ),
                Text(
                  action,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.ink2),
                ),
              ],
            ),
          ),
        )),
      ),
    );
  }

  Widget _read(SkyTheme c, String k, String alt, String? bigText, int bigSec, bool set, bool greet, double bigSize, ({String txt, bool quiet}) tip, bool nowBtn, double el, CurFast? cur, {String? last, String? clock}) {
    final kStyle = TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.ink2, height: 1.3, letterSpacing: .15);
    // on the season's paper the digits are Song type (轻伴's 节后轻断季, "甲 水墨宣纸"), as a calendar prints them
    final digits = TextStyle(
      fontFamily: c.paper ? cnSong : kFont,
      fontSize: bigSize,
      fontWeight: c.paper ? FontWeight.w400 : FontWeight.w300,
      height: 1,
      letterSpacing: (c.paper ? -.02 : -.045) * bigSize,
      color: set ? c.ink2 : c.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    Widget big;
    if (bigText != null) {
      final gs = math.min(40.0, MediaQuery.of(context).size.width * .105);
      big = Padding(
        padding: EdgeInsets.only(top: gs * .2),
        child: Text(
          bigText,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: gs, fontWeight: greet ? FontWeight.w600 : FontWeight.w300, height: 1.15, letterSpacing: -.01 * gs, color: c.ink),
        ),
      );
    } else {
      final str = clock ?? hms(bigSec);
      big = Semantics(
        label: clock ?? _spoken(bigSec),
        excludeSemantics: true,
        child: FittedBox(
          key: const ValueKey('digits'),
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              for (final ch in str.split(''))
                ch == ':'
                    ? SizedBox(
                        width: .26 * bigSize,
                        child: Transform.translate(
                          offset: Offset(0, -.08 * bigSize),
                          child: Opacity(
                            opacity: .4,
                            child: Text(':', textAlign: TextAlign.center, style: digits.copyWith(letterSpacing: 0)),
                          ),
                        ),
                      )
                    : Text(ch, style: digits),
              // the negative tracking also follows the last digit; give it back so the digits are centred on their ink
              SizedBox(width: -digits.letterSpacing!),
            ],
          ),
        ),
      );
      if (s.cur != null && el < (cur?.goalH ?? 0)) {
        big = GestureDetector(
          onTap: () {
            s.toggleElapsed();
            Haptics.play('light');
            setState(() {});
          },
          child: big,
        );
      }
    }
    final bodyNow = cur != null ? body[bodyStage(el)].id : 'digest';
    final flame = nowBtn && cur != null ? flameAt(el, cur.goalH) : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
      child: Column(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 20),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              children: [
                Text(k, key: const ValueKey('readK'), style: kStyle),
                if (alt.isNotEmpty)
                  Text(
                    '·  $alt',
                    style: kStyle.copyWith(fontWeight: FontWeight.w400, fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 4),
            child: AnimatedDefaultTextStyle(duration: const Duration(milliseconds: 500), style: digits, child: big),
          ),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              const SizedBox(width: double.infinity), // full width, so the body-now button is inside the box and can be tapped
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 42, maxWidth: 270),
                  child: AnimatedOpacity(
                    opacity: tip.quiet ? 0 : 1,
                    duration: const Duration(milliseconds: 700),
                    child: Text(
                      tip.txt,
                      key: const ValueKey('tip'),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, height: 1.4, color: c.ink2, letterSpacing: -.2),
                    ),
                  ),
                ),
              ),
              if (nowBtn)
                Positioned(
                  top: -6,
                  child: GestureDetector(
                    onTap: () => nowSheet(context, s),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_l('Your body now: ', '身体此刻：'), style: TextStyle(fontSize: 15, color: c.ink2)),
                          if (flame != null) ...[
                            ExcludeSemantics(
                              child: AnimatedBuilder(
                                animation: _kindle,
                                builder: (context, _) => Flame(key: const ValueKey('bodyFlame'), size: 18 + 4 * flame, scale: _kScale(_kv), glow: _kGlow(_kv)),
                              ),
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            nowTx[bodyNow]!.s[_zh ? 1 : 0],
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink),
                          ),
                          const SizedBox(width: 5),
                          LineIcon(LineIcon.chevUp, key: const ValueKey('bodyUp'), size: 12, box: 14, stroke: 2, color: c.ink2),
                        ],
                      ),
                    ),
                  ),
                ),
              if (last != null)
                Positioned(
                  top: -6,
                  child: GestureDetector(
                    key: const ValueKey('lastLine'),
                    onTap: () => lastFastSheet(context, s),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_l('Last fast: ', '上次断食：'), style: TextStyle(fontSize: 15, color: c.ink2)),
                          Text(last, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink, fontFeatures: const [FontFeature.tabularFigures()])),
                          const SizedBox(width: 5),
                          LineIcon(LineIcon.chevUp, key: const ValueKey('lastUp'), size: 12, box: 14, stroke: 2, color: c.ink2),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _spoken(int sec) {
    final h = sec ~/ 3600, m = sec % 3600 ~/ 60;
    return _zh ? '$h 小时 $m 分' : '$h ${h == 1 ? 'hour' : 'hours'} $m ${m == 1 ? 'minute' : 'minutes'}';
  }

  Widget _track(SkyTheme c, int n, double tt, bool lineOn, double? evtT, String evtLabel, String capA, String capB, bool gA, bool gB, String tmA, String tmB, bool edA, String mode, bool hide, List<({String id, double t, int state})> signs, {List<({double t, String label, bool past, bool next})> prays = const [], String prNext = ''}) {
    final cap = TextStyle(fontSize: _zh ? 12 : 11, fontWeight: FontWeight.w600, height: 1.2, letterSpacing: _zh ? .24 : .77, color: c.ink2);
    final tm = TextStyle(fontSize: 18, fontWeight: FontWeight.w600, height: 1.2, letterSpacing: -.18, color: c.ink, fontFeatures: const [FontFeature.tabularFigures()]);
    // Both ends sit exactly on the 16 pt margin, like the button and the cards. Letter spacing also lands after the
    // last letter, so the right-hand texts are nudged by that much to end on the margin too.
    Widget end(String capT, bool g, String time, bool right, {bool edit = false}) => Padding(
      key: ValueKey(right ? 'trackEnd' : 'trackStart'),
      padding: const EdgeInsets.only(top: 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Column(
          crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Transform.translate(
              offset: Offset(right ? cap.letterSpacing! : 0, 0),
              child: Text(_zh ? capT : capT.toUpperCase(), style: cap),
            ),
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SkyGlyph(moon: g, rim: c.rim, size: 14, ink: c.paper),
                const SizedBox(width: 7),
                Transform.translate(
                  offset: Offset(right && !edit ? tm.letterSpacing! : 0, 0),
                  child: Text(time, style: tm),
                ),
                if (edit) ...[const SizedBox(width: 7), LineIcon(Ph.cn(Ph.pencil, LineIcon.edit), size: 14, stroke: 1.8, color: c.ink2)],
              ],
            ),
          ],
        ),
      ),
    );
    return Visibility(
      visible: !hide,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(
          children: [
            LayoutBuilder(
              builder: (context, b) {
                final arc = AnimatedBuilder(
                  animation: _kindle,
                  builder: (context, _) => CustomPaint(
                    size: Size(b.maxWidth, 64 * b.maxWidth / 342),
                    painter: TrackPainter(
                      c: c,
                      n: n,
                      t: tt,
                      lineOn: lineOn,
                      evtT: evtT,
                      evtLabel: evtLabel,
                      fontScale: 342 / b.maxWidth,
                      signs: signs,
                      glow: signs.any((g) => g.id == 'switch' && g.state == 2) ? _kGlow(_kv) : 0,
                      prays: prays,
                    ),
                  ),
                );
                if (prNext.isEmpty) return arc;
                return Semantics(
                  button: true,
                  label: _l('Prayer times. Next: $prNext', '礼拜时间。下一次：$prNext'),
                  excludeSemantics: true,
                  child: GestureDetector(key: const ValueKey('prayArc'), behavior: HitTestBehavior.opaque, onTap: () => prayerSheet(context, s), child: arc),
                );
              },
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                edA
                    ? Semantics(
                        button: true,
                        child: GestureDetector(
                          onTap: () {
                            if (s.cur != null) {
                              startEdit(context, s);
                            } else if (mode == 'eat' && s.lastFast != null) {
                              editFastSheet(context, s, s.lastFast!);
                            }
                          },
                          child: end(capA, gA, tmA, false, edit: true),
                        ),
                      )
                    : end(capA, gA, tmA, false),
                end(capB, gB, tmB, true),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 轻伴's 节后轻断季 on Today: 「节后轻断 · 第 N 天」 and the season's days as dots (lib/ui/spring_card.dart).
  /// [bare]: the same words and dots as a row inside 轻伴's card with no fast (0.289.0).
  Widget _spring(int n, SpringSeason se, List<Fast> sf, int st, List<({String status, bool today})> dots, bool open, bool none, {bool bare = false, bool said = false}) {
    final fd = fastDays(sf);
    final lit = {for (var i = 1; i <= se.days; i++) if (fd.containsKey(addDays(se.first, i - 1))) i};
    final lantern = lanternDays.contains(dayKey(now)) || (s.springPreview != null && n == 7);
    final head = st > 0 ? '$st 天连续' : (none ? '还没有连续记录' : '目前没有连续记录');
    // the right side says the cheat days, as the everyday streak row does (Tengbo, 2026-12-12: "banner 最好也能加上，就是
    // 还有一个弹性日"); on 元宵 the night comes first
    final cheat = _cheatLine(said: said);
    return Padding(
      padding: bare ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: SpringCard(
        key: const ValueKey('springCard'),
        day: n,
        days: se.days,
        lit: lit,
        note: lantern ? '今晚元宵 · $cheat' : cheat,
        onTap: open ? () => streakSheet(context, s, head, dots) : null,
        bare: bare,
      ),
    );
  }

  /// The cheat days in one line, under the streak and on the season's card: one set ahead for tomorrow is the news;
  /// otherwise how many are left.
  /// [said]: the card over this row already says until when the cheat day runs (0.343.0), so the row says what is left.
  String _cheatLine({bool said = false}) {
    final b = s.flex.bank ?? 0;
    final span = s.cheatTomorrow(now) ? s.cheatSpan(addDays(dayKey(now), 1)) : null;
    return s.cheatTomorrow(now) && !said
        ? (span != null ? _l('Cheat day until ${nearTxt(span.b, now, false)}', '弹性日到${nearTxt(span.b, now, true)}') : _l('Cheat day tomorrow', '明天是弹性日'))
        : b == 0
        ? _l('No cheat days left', '弹性日已用完')
        : _l('$b cheat ${b == 1 ? 'day' : 'days'} left', '还有 $b 个弹性日');
  }

  /// [bare]: the same row without its glass, inside 轻伴's card with no fast (0.289.0).
  Widget _streak(SkyTheme c, int st, bool cm, List<({String status, bool today})> dots, bool offOn, bool none, {bool bare = false, bool said = false}) {
    final txt = cm
        ? _l('This week', '这一周')
        : st > 0
        ? _l('$st ${st == 1 ? 'day' : 'days'} in a row', '$st 天连续')
        : none
        ? _l('No streak yet', '还没有连续记录')
        : _l('No streak running', '目前没有连续记录');
    final open = !offOn && !cm, sub = _cheatLine(said: said);
    final row = Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                txt,
                maxLines: bare ? 1 : null,
                overflow: bare ? TextOverflow.ellipsis : null,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.ink, height: 1.25),
              ),
              if (open)
                Text(
                  sub,
                  key: const ValueKey('streakSub'),
                  maxLines: bare ? 1 : null,
                  overflow: bare ? TextOverflow.ellipsis : null,
                  style: TextStyle(fontSize: 13, color: c.ink2, height: 1.3),
                ),
            ],
          ),
        ),
        for (var i = 0; i < dots.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          _Dot(c: c, done: dots[i].status == 'done' || (cm && dots[i].status == 'early'), flex: !cm && (dots[i].status == 'flex' || dots[i].status == 'off'), today: dots[i].today),
        ],
        if (open) ...[
          const SizedBox(width: 12),
          SizedBox(key: const ValueKey('streakChev'), width: 8, height: 14, child: LineIcon(LineIcon.chev, size: 8, box: 8, stroke: 2, color: c.ink2)),
        ],
      ],
    );
    if (bare) {
      return Semantics(
        button: open,
        child: GestureDetector(
          key: const ValueKey('streak'),
          behavior: HitTestBehavior.opaque,
          onTap: open ? () => streakSheet(context, s, txt, dots) : null,
          // the today dot's ring reaches a point past its box
          child: Padding(padding: const EdgeInsets.only(right: 1), child: SizedBox(height: 52, child: row)),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Semantics(
        button: open,
        child: GestureDetector(
          onTap: open ? () => streakSheet(context, s, txt, dots) : null,
          child: Glass(
            key: const ValueKey('streak'),
            color: c.glass,
            radius: BorderRadius.circular(14),
            saturate: 1.4,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: EdgeInsets.fromLTRB(16, open ? 10 : 0, open ? 14 : 16, open ? 10 : 0),
              child: row,
            ),
          ),
        ),
      ),
    );
  }

  /// [tap] replaces Start and the hold (Ramadan's buttons are plain taps); [quiet] draws it as glass, like End.
  /// "Fast until sunset" (0.196.0): quiet glass under the main button; a plain tap starts the day's fast from dawn.
  /// Under "Start from 20:00": the quiet way to count from now instead, for someone who ate after the planned time.
  Widget _nowInstead(SkyTheme c) {
    final label = _l('Start now instead', '改为现在开始');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Pressable(
          key: const ValueKey('startNow'),
          scale: .97,
          onTap: startFlow,
          child: SizedBox(
            height: 44,
            width: double.infinity,
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: c.ink, letterSpacing: -.3),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sunnaButton(SkyTheme c, String label, String hint) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Semantics(
      button: true,
      label: label,
      hint: hint,
      excludeSemantics: true,
      child: Pressable(
        key: const ValueKey('sunnaGo'),
        scale: .97,
        onTap: () {
          s.sunnaStart(now);
          Haptics.play('medium');
          Sounds.play('start');
          _lastHour = -1;
          setState(() {});
        },
        child: Glass(
          color: c.glass,
          blur: 24,
          saturate: 1.8,
          radius: BorderRadius.circular(999),
          edge: c.ink.withValues(alpha: .14),
          child: SizedBox(
            height: 54,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.ink, letterSpacing: -.4),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// [dim]: a cheat day is on, so Start looks closed; a tap still says how to open it (Tengbo, 2026-12-17: "开始断食的这个键
  /// 就应该不能被按了 … 如果说用户要去按 那这个键就会去提醒").
  Widget _actButton(SkyTheme c, String label, bool ending, bool rest, {VoidCallback? tap, bool quiet = false, bool dim = false}) {
    final glass = ending || quiet;
    // Start is solid in the sky's own ink, white at night and near black by day, so it belongs to every sky and is still
    // the one solid thing on the page (Tengbo, 2026-12-22, of the yellow one on the real sky: "why the start fast button
    // here is not aligned with the background color", picked "乙 墨色实心"); on the season's paper it is seal red with
    // cream words, as setup's buttons are, and the glass has an ink hairline
    final bg = glass ? c.glass : (c.paper ? SpringColors.seal : c.ink), fg = glass ? c.ink : (c.paper ? const Color(0xFFFBF6EC) : c.onInk);
    final fill = ending ? c.ink.withValues(alpha: .16) : const Color(0x29000000);
    final btn = AnimatedBuilder(
      animation: _hold,
      // the press: the pill shrinks a touch. The glass does the scaling itself, so its blur is never scaled
      builder: (context, _) => TweenAnimationBuilder<double>(
        tween: Tween(end: _holding ? .97 : 1.0),
        duration: const Duration(milliseconds: 100),
        builder: (context, press, _) => QbLift(c: c, kind: glass ? QbLiftKind.glassButton : QbLiftKind.button, scale: press, tone: bg, child: Glass(
          key: const ValueKey('act'),
          color: bg,
          blur: glass ? 24 : 0,
          saturate: glass ? 1.8 : 1,
          radius: BorderRadius.circular(999),
          edge: glass ? c.ink.withValues(alpha: c.paper ? .3 : .14) : null,
          scale: press,
          child: SizedBox(
            height: 54,
            // clipped to the pill, so the fill's square corners never show (Android has no glass clip of its own)
            child: ClipRRect(
              key: const ValueKey('actFill'),
              borderRadius: BorderRadius.circular(999),
              child: Stack(
                children: [
                  // 轻伴: the button is a little round, lighter above and darker at its foot
                  if (QbLight.lift && QbLight.on(context)) Positioned.fill(child: DecoratedBox(decoration: QbLight.sheen(glass))),
                  Positioned.fill(
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: _hold.value,
                      child: ColoredBox(color: fill),
                    ),
                  ),
                  Center(
                    child: Text(
                      label,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: fg, letterSpacing: -.4),
                    ),
                  ),
                ],
              ),
            ),
          ),
        )),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: tap ?? (ending ? _endAsk : () => startFlow(from: _late)),
        child: tap != null
            ? GestureDetector(behavior: HitTestBehavior.opaque, onTap: tap, child: btn)
            : dim
            ? GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => startFlow(from: _late), child: Opacity(key: const ValueKey('actDim'), opacity: .4, child: btn))
            : GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: ending ? (_) => _holdBegin() : null,
          onTapUp: ending ? (_) => _holdEnd() : null,
          onTapCancel: ending ? _holdEnd : () => _swallow = false,
          onTap: ending
              ? null
              : () {
                  if (_swallow) {
                    _swallow = false;
                    return;
                  }
                  startFlow(from: _late);
                },
          child: btn,
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final SkyTheme c;
  final bool done, flex, today;
  const _Dot({required this.c, required this.done, required this.flex, required this.today});
  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size.square(12), painter: _DotP(c, done, flex, today));
}

class _DotP extends CustomPainter {
  final SkyTheme c;
  final bool done, flex, today;
  _DotP(this.c, this.done, this.flex, this.today);
  @override
  void paint(Canvas canvas, Size size) {
    const ctr = Offset(6, 6);
    if (today) {
      canvas.drawCircle(
        ctr,
        7,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = c.ink.withValues(alpha: .3),
      );
    }
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = done ? c.ink : c.ink2;
    if (done) canvas.drawCircle(ctr, 6, Paint()..color = c.ink);
    if (flex && !done) {
      const segs = 8;
      for (var i = 0; i < segs; i++) {
        canvas.drawArc(Rect.fromCircle(center: ctr, radius: 5.25), i * 2 * math.pi / segs, math.pi / segs, false, ring);
      }
    } else {
      canvas.drawCircle(ctr, 5.25, ring);
    }
  }

  @override
  bool shouldRepaint(_DotP o) => o.c != c || o.done != done || o.flex != flex || o.today != today;
}
