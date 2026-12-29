import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../native/device.dart';
import '../native/haptics.dart';
import '../native/wallpaper.dart';
import 'first_hints.dart';
import 'icons.dart';
import 'l10n.dart';
import 'moon_still.dart';
import 'orb.dart';
import 'sky_lanterns.dart';
import 'sky.dart';
import 'today_parts.dart';

/// What the close-up says beside the moon: Today's own words, so the time is never out of sight.
@immutable
class MoonInfo {
  final String pill; // "Night · 5 h in · 31%"
  final String cap; // "Time left"
  final String time; // "10:59:38"
  final String spoken; // the time as a screen reader says it

  /// 轻伴's 节后轻断季, 元宵 night (Tengbo picked 孔明灯 for it, 2026-12-10): the moon is full whatever the fast, sky
  /// lanterns rise past it, and [greet] stands above the time.
  final bool lantern;
  final String greet;

  /// 轻伴's moon page (0.288.0, lib/ui/moon_still.dart): the pill names the place (0.334.0) and the lower half is a
  /// sentence over the 农历 date (0.304.0), in place of [pill], [cap] and [time]. Null in Bluemoon, whose close-up keeps its timer.
  final MoonStill? still;

  /// Bluemoon since 0.340.0: the place and the sky's next turn, on the pill in place of [pill]; a tap opens "Moon and sun".
  final MoonSpot? spot;
  const MoonInfo({required this.pill, required this.cap, required this.time, required this.spoken, this.lantern = false, this.greet = '', this.still, this.spot});
  @override
  bool operator ==(Object other) =>
      other is MoonInfo && other.pill == pill && other.cap == cap && other.time == time && other.spoken == spoken && other.lantern == lantern && other.greet == greet && other.still == still && other.spot == spot;
  @override
  int get hashCode => Object.hash(pill, cap, time, spoken, lantern, greet, still, spot);
}

/// Where the moon's disc is, [z] of the way from its place on Today ([c0], radius [r0]) to the close-up.
/// The size grows by the same factor in each equal step, and the centre moves with the size, so the moon grows out of
/// one point instead of sliding first and growing after. In the close-up the disc is as wide as twice the screen and
/// the light fills the screen as far as the moon is lit: a moon that is 70% lit shows 70% light. Under half lit it
/// shows as much light as there is, up to half the screen (a thin moon's whole lit band, out to its rim). Until 0.142.0
/// the edge of the light always lay near the middle, and half the screen was shadow however full the moon was (Tengbo,
/// 2026-12-03: "the fade ... is a bit too much"). The sun ([moon] 0) has no such edge: it sits a little to the right,
/// so its own rim curves down the left of the screen.
({Offset c, double r}) moonDisc(double z, Offset c0, double r0, Size screen, double p, bool wane, [double moon = 1]) {
  final r1 = math.min(screen.width, screen.height * .5);
  // how much of the width the light takes; the lit band is 2p radii wide where the disc is widest
  final q = p.clamp(0.0, 1.0), share = q > .5 ? q : math.min(2 * q, .5);
  final off = ui.lerpDouble(.36, (wane ? -1 : 1) * (2 * q - share - .5), moon.clamp(0.0, 1.0))!;
  final c1 = Offset(screen.width / 2 + off * r1, screen.height * .44);
  if (r1 <= r0) return (c: c0, r: r0);
  final r = r0 * math.pow(r1 / r0, z).toDouble(), e = (r - r0) / (r1 - r0);
  return (c: c0 + (c1 - c0) * e, r: r);
}

/// The moon, large: a tap on Today's moon grows it past the edges of the screen (Tengbo picked this on 2026-12-02, after
/// Apple's Astronomy wallpaper). The light is a real phase here, and a drag turns the Moon under the finger.
/// By day it is the Sun (since 0.136.0): NASA's whole-Sun map, as on Today (since 0.137.0), all of it lit here, turned the
/// same way.
/// Today's own moon steps aside while this one is up, so there is only ever one.
class MoonCloseUp extends StatefulWidget {
  final OrbState orb;
  final ValueListenable<MoonInfo?> info;
  final SkyTheme sky;

  /// A finger on Today is pulling the moon out ([pull], [release]): it opens with the moon still in its place and
  /// goes where the finger takes it, with no spring until the finger lets go.
  final bool pulled;
  const MoonCloseUp._(this.orb, this.info, this.sky, this.pulled, {super.key});

  static bool _up = false;
  static _MoonCloseUpState? _live;
  // While a finger pulls the moon out, the close-up is drawn above the pages without being a page of its own: opening
  // a page takes every finger off the screen (Flutter's Navigator cancels them), which would end the pull as it began.
  // When the finger lets go and the moon carries on, this same close-up becomes the page a tap would have opened.
  static OverlayEntry? _entry;
  static final _same = GlobalKey();
  // what the finger did before the close-up's first frame
  static double _pendDy = 0;
  static double? _pendRel;

  /// How far a finger travels before letting go carries the moon on (down, from Today) or sends it back (up, from the
  /// close-up). A quick flick counts for more than it travelled.
  static const commit = 140.0;

  /// The finger that pulled the moon out is now [dy] below where it started.
  static void pull(double dy) {
    _pendDy = dy;
    _live?._pullTo(dy);
  }

  /// That finger let go, moving down at [vy] points a second.
  static void release(double vy) {
    final s = _live;
    if (s != null) {
      s._pullEnd(vy);
    } else if (_up) {
      _pendRel = vy;
    }
  }

  /// The disc as it was last painted, for tests.
  @visibleForTesting
  static ({Offset c, double r})? lastDisc;

  /// How far the Moon was turned when it was last painted (radians east, north), for tests.
  @visibleForTesting
  static Offset lastTurn = Offset.zero;

  /// 1 when the Sun was last painted from the fine map, 0 when from the small one Today uses, for tests.
  @visibleForTesting
  static double lastSun = 0;

  /// How much of 轻伴's season ink the ball last showed (the shader's uInk × (1 − uK)): 1 is Today's painting, 0 the real
  /// Moon or Sun, for tests.
  @visibleForTesting
  static double lastInk = 0;

  /// 轻伴's moon clock: with no touch for this long the buttons and the hint step back and the pill and the sentence stay;
  /// a tap brings them back.
  static const quietAfter = Duration(seconds: 6);

  /// And the screen stays on for this long after the last touch, longer only on a charger.
  static const awakeFor = Duration(minutes: 30);

  /// The hint goes once someone has turned the moon, until the app starts again.
  static bool _turned = false;
  @visibleForTesting
  static void reset() {
    _turned = false;
    _up = false;
    _live = null;
    _entry?.remove();
    _entry = null;
    _pendDy = 0;
    _pendRel = null;
    lastDisc = null;
    lastTurn = Offset.zero;
    lastSun = 0;
    lastInk = 0;
  }

  /// Told whenever the close-up opens (Today marks its first-time hint for the pull down as done).
  static VoidCallback? onOpen;

  /// What a tap on the pill opens, Today's sheet "Moon and sun" (0.334.0; Bluemoon too since 0.340.0).
  static VoidCallback? onPlace;

  static bool open(BuildContext context, OrbState orb, ValueListenable<MoonInfo?> info, {bool pulled = false}) {
    if (_up || info.value == null) return false;
    onOpen?.call();
    final sky = context.getInheritedWidgetOfExactType<SkyScope>()?.c ?? SkyTheme.night;
    _up = true;
    _pendDy = 0;
    _pendRel = null;
    final nav = Navigator.of(context, rootNavigator: true), over = nav.overlay;
    if (pulled && over != null) {
      _entry = OverlayEntry(builder: (_) => MoonCloseUp._(orb, info, sky, true, key: _same));
      over.insert(_entry!);
    } else {
      nav.push(_page(orb, info, sky, false));
    }
    return true;
  }

  static Route<void> _page(OrbState orb, ValueListenable<MoonInfo?> info, SkyTheme sky, bool pulled) => PageRouteBuilder<void>(
    opaque: false,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    // the same key as the one drawn above the pages, so the close-up can move between the two without being drawn anew
    pageBuilder: (_, _, _) => MoonCloseUp._(orb, info, sky, pulled, key: _same),
  );

  @override
  State<MoonCloseUp> createState() => _MoonCloseUpState();
}

class _MoonCloseUpState extends State<MoonCloseUp> with TickerProviderStateMixin {
  // 0: the moon in its place on Today. 1: the close-up. A spring takes it there and back, and can be turned round on the way
  late final AnimationController _z = AnimationController.unbounded(vsync: this);
  // the Moon turned by the finger, radians: to the east and to the north
  late final AnimationController _ax = AnimationController.unbounded(vsync: this), _ay = AnimationController.unbounded(vsync: this);
  // Reduce Motion: no growing; the close-up fades in where it is
  late final AnimationController _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
  Timer? _quietT, _awakeT;
  // the buttons and the hint have stepped back; and whether they had when the finger now on the screen came down
  bool _quiet = false, _downQuiet = false;
  static final _open = SpringDescription.withDampingRatio(mass: 1, stiffness: 170, ratio: 1);
  static final _shut = SpringDescription.withDampingRatio(mass: 1, stiffness: 230, ratio: 1);
  static final _turn = SpringDescription.withDampingRatio(mass: 1, stiffness: 120, ratio: 1);
  static const _maxX = 1.0;
  // north and south the Sun turns less far than the Moon: near its poles NASA's map is filled in, not seen
  double get _maxY => ui.lerpDouble(.4, .55, widget.orb.widget.moon.clamp(0.0, 1.0))!;

  ui.FragmentShader? _shader;
  ({ui.Image albedo, ui.Image relief})? _fine;
  // the Sun's surface three times finer than Today's, read when there is any sun in the disc
  ui.Image? _sun;
  bool _sunAsked = false;
  final _loaded = ValueNotifier(0);
  late MoonInfo _info = widget.info.value!;
  double _to = 1, _rawX = 0, _rawY = 0;
  bool _reduce = false, _started = false, _gone = false, _dragging = false;
  Rect _from = Rect.zero;
  // a finger has the moon's size: pulling it out from Today, or pushing it back from the close-up
  bool _pulling = false, _closing = false, _past = false;
  double _pullBase = 0, _pullDy = 0;
  Offset _down = Offset.zero;

  @override
  void initState() {
    super.initState();
    _shader = widget.orb.assets?.program.fragmentShader();
    widget.info.addListener(_onInfo);
    MoonCloseUp._live = this;
    if (_info.still != null) _touched();
  }

  /// 轻伴's moon clock, at every touch and when it opens: the buttons are there, the screen stays on, and both clocks
  /// start again.
  void _touched() {
    _quietT?.cancel();
    _awakeT?.cancel();
    if (_gone || _to == 0) return;
    if (_quiet && mounted) setState(() => _quiet = false);
    _quietT = Timer(MoonCloseUp.quietAfter, () {
      if (mounted && !_gone && _info.still != null) setState(() => _quiet = true);
    });
    Device.awake(true);
    _awakeT = Timer(MoonCloseUp.awakeFor, _sleepy);
  }

  // half an hour with no touch: on a charger the clock stays, otherwise the phone may dim as it is set to
  Future<void> _sleepy() async {
    final on = await Device.charging();
    if (!mounted || _gone) return;
    if (on) {
      _awakeT = Timer(MoonCloseUp.awakeFor, _sleepy);
    } else {
      Device.awake(false);
    }
  }

  void _untouched() {
    _quietT?.cancel();
    _awakeT?.cancel();
    Device.awake(false);
  }

  /// The Moon's fine maps, only when the Moon shows (0.215.1): by day the close-up is the Sun, which never reads them,
  /// and the two maps are 4096 x 2048 each (32 MB apiece once opened), so a day's close-up opened slower and held them
  /// for nothing.
  bool _moonAsked = false;
  void _askMoon() {
    if (_moonAsked || widget.orb.widget.moon <= .001) return;
    _moonAsked = true;
    OrbAssets.fine().then((f) {
      if (!mounted) {
        f?.albedo.dispose();
        f?.relief.dispose();
        return;
      }
      _fine = f;
      _loaded.value++;
    });
  }

  void _askSun() {
    if (_sunAsked || widget.orb.widget.moon >= .999) return;
    _sunAsked = true;
    OrbAssets.sunFine().then((im) {
      if (!mounted) {
        im?.dispose();
        return;
      }
      _sun = im;
      _loaded.value++;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _askMoon();
    _askSun();
    if (_started) return;
    _started = true;
    _measure();
    if (_reduce) {
      _z.value = 1;
      _fade.forward().whenComplete(() => _hideOrb(true));
    } else if (widget.pulled) {
      _fade.value = 1;
      _pulling = true;
      _closing = _past = false;
      _pullBase = _edge(0);
      _z.value = _zFor(_pullBase + MoonCloseUp._pendDy);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _hideOrb(true);
        // the finger was quicker than the first frame
        final v = MoonCloseUp._pendRel;
        if (v != null && mounted) _pullEnd(v);
      });
    } else {
      _fade.value = 1;
      _z.animateWith(SpringSimulation(_open, 0, 1, 0, tolerance: _tol)).whenCompleteOrCancel(() => _rest(1));
      // one frame with both moons, drawn alike in the same place, then Today's steps aside
      WidgetsBinding.instance.addPostFrameCallback((_) => _hideOrb(true));
    }
  }

  static const _tol = Tolerance(distance: .0005, velocity: .005);

  void _hideOrb(bool v) {
    if (widget.orb.mounted) widget.orb.away = v;
  }

  void _measure() {
    final box = widget.orb.mounted ? widget.orb.context.findRenderObject() as RenderBox? : null;
    if (box != null && box.attached && box.hasSize) _from = box.localToGlobal(Offset.zero) & box.size;
  }

  void _onInfo() {
    final v = widget.info.value;
    if (v == null) {
      _go(0);
    } else if (mounted) {
      setState(() => _info = v);
    }
  }

  // the room the close-up is drawn in: its own once it is laid out, the app's before that
  Size get _screen {
    for (final c in [context, Navigator.of(context, rootNavigator: true).context]) {
      final b = c.findRenderObject();
      if (b is RenderBox && b.attached && b.hasSize) return b.size;
    }
    return MediaQuery.sizeOf(context);
  }

  // The finger holds the moon by its lower edge: the edge moves as far as the finger does, so the moon grows under it.
  double _edge(double z) {
    final d = moonDisc(z.clamp(0.0, 1.0), _from.center, _from.width * 84 / 236, _screen, widget.orb.shownP, widget.orb.widget.wane, widget.orb.widget.moon);
    return d.c.dy + d.r;
  }

  double _zFor(double edge) {
    final a = _edge(0), b = _edge(1);
    // a screen too small for the moon to grow on: the way is 300 points long
    if (b - a < 1) return ((edge - a) / 300).clamp(0.0, 1.0);
    if (edge <= a) return 0;
    if (edge >= b) return 1;
    var lo = 0.0, hi = 1.0;
    for (var i = 0; i < 22; i++) {
      final m = (lo + hi) / 2;
      if (_edge(m) < edge) {
        lo = m;
      } else {
        hi = m;
      }
    }
    return (lo + hi) / 2;
  }

  void _pullTo(double dy) {
    if (!_pulling || _gone || !mounted) return;
    _pullDy = dy;
    if (_reduce) return;
    // one soft tick where letting go changes what happens
    final past = _closing ? dy <= -MoonCloseUp.commit : dy >= MoonCloseUp.commit;
    if (past != _past) {
      _past = past;
      Haptics.play('light');
    }
    _z.value = _zFor(_pullBase + dy);
  }

  void _pullEnd(double vy) {
    if (!_pulling || _gone || !mounted) return;
    _pulling = false;
    MoonCloseUp._pendRel = null;
    if (_reduce) {
      // nothing moved with the finger: a clear swipe up closes
      if (_closing && _pullDy <= -48) _go(0);
      return;
    }
    // where the finger was heading counts, not only where it was: a flick glides on for a tenth of its speed
    final reach = _pullDy + vy * .1, e = _pullBase + _pullDy;
    final to = _closing ? (reach <= -MoonCloseUp.commit ? 0.0 : 1.0) : (reach >= MoonCloseUp.commit ? 1.0 : 0.0);
    // and the spring starts at the finger's speed, so there is no seam where it lets go
    final vz = (_zFor(e + 1) - _zFor(e - 1)) / 2 * vy;
    _go(to, vz);
  }

  /// To the close-up (1) or back to Today (0), from wherever it is and as fast as it is moving.
  void _go(double to, [double? speed]) {
    if (_gone || !mounted) return;
    if (_to == to && (_z.isAnimating || _fade.isAnimating)) return;
    _to = to;
    _pulling = false;
    if (to == 1) _page();
    if (_info.still != null) to == 0 ? _untouched() : _touched();
    if (to == 0) {
      _unpage();
      _dragging = false;
      _spin(_ax, 0, 0);
      _spin(_ay, 0, 0);
    }
    if (_reduce) {
      if (to == 0) {
        _hideOrb(false);
        _fade.reverse().whenComplete(_leave);
      } else {
        _fade.forward().whenComplete(() => _hideOrb(true));
      }
      setState(() {});
      return;
    }
    _z.animateWith(SpringSimulation(to == 0 ? _shut : _open, _z.value, to, speed ?? _z.velocity, tolerance: _tol)).whenCompleteOrCancel(() => _rest(to));
    setState(() {});
  }

  // the finger has let go and the moon is going to the close-up: from here on it is a page, with the system's back
  // gesture and a screen reader's own, like the one a tap opens. The same close-up moves over; nothing is drawn anew.
  void _page() {
    final e = MoonCloseUp._entry;
    if (e == null) return;
    MoonCloseUp._entry = null;
    Navigator.of(context, rootNavigator: true).push(MoonCloseUp._page(widget.orb, widget.info, widget.sky, true));
    e.remove();
  }

  // On the way back Today takes the finger again at once. Tengbo, 2026-12-06: "when it goes back, and I was pressing
  // on the other area of the UI, it still shows the moon in full size". A page holds every touch until it is gone (its
  // barrier), and a tap on the close-up turned it round, so a tap on Today while the moon shrank opened it again. Now
  // the page gives way to the same close-up drawn above the pages, which lets every touch through to Today.
  void _unpage() {
    if (MoonCloseUp._entry != null) return;
    final r = ModalRoute.of(context), nav = Navigator.of(context, rootNavigator: true), over = nav.overlay;
    if (r == null || over == null) return;
    final w = widget;
    final e = OverlayEntry(builder: (_) => MoonCloseUp._(w.orb, w.info, w.sky, w.pulled, key: MoonCloseUp._same));
    MoonCloseUp._entry = e;
    over.insert(e);
    nav.removeRoute(r);
  }

  // a spring stops a hair short of its end: put it exactly there, and leave once it is back on Today
  void _rest(double to) {
    if (!mounted || _gone || _to != to || _z.isAnimating || _pulling) return;
    _z.value = to;
    if (to == 0) _leave();
  }

  void _leave() {
    if (_gone || !mounted || _to != 0) return;
    _gone = true;
    _hideOrb(false);
    MoonCloseUp._up = false;
    final e = MoonCloseUp._entry;
    if (e != null) {
      MoonCloseUp._entry = null;
      e.remove();
      return;
    }
    final r = ModalRoute.of(context);
    if (r != null) Navigator.of(context).removeRoute(r);
  }

  void _spin(AnimationController a, double to, double v) {
    if (_reduce || (a.value - to).abs() < .0005 && v.abs() < .01) {
      a.value = to;
    } else {
      a.animateWith(SpringSimulation(_turn, a.value, to, v, tolerance: _tol)).whenCompleteOrCancel(() {
        if (mounted && !a.isAnimating && !_dragging) a.value = to;
      });
    }
  }

  // past its limit the Moon still follows, less and less, and comes back when let go
  static double _band(double raw, double max) {
    final over = raw.abs() - max;
    if (over <= 0) return raw;
    const d = .7, c = .55;
    return raw.sign * (max + over * d * c / (d + c * over));
  }

  double get _radius => moonDisc(_z.value, _from.center, _from.width * 84 / 236, _screen, widget.orb.shownP, widget.orb.widget.wane, widget.orb.widget.moon).r;

  void _panStart(DragStartDetails d) {
    if (_to == 0 || _pulling) return;
    // A frame between the start and the finger's next move: Flutter sums a pan's moves by frame, and with no frame in
    // between, the first move would also carry the distance the finger went before the pan was recognised, and the moon
    // would jump by it. Today's moon used to keep a frame coming all the time; it rests now (0.215.1).
    SchedulerBinding.instance.scheduleFrame();
    // up sends the moon back the way it came, with the finger; any other way turns the Moon
    final m = d.globalPosition - _down;
    if (m.dy < 0 && m.dy.abs() > m.dx.abs()) {
      _pulling = _closing = true;
      _past = false;
      _pullDy = 0;
      if (!_reduce) {
        _z.stop();
        _pullBase = _edge(_z.value);
      }
      return;
    }
    _dragging = true;
    _ax.stop();
    _ay.stop();
    _rawX = _ax.value.clamp(-_maxX, _maxX);
    _rawY = _ay.value.clamp(-_maxY, _maxY);
    if (!MoonCloseUp._turned) setState(() => MoonCloseUp._turned = true);
  }

  void _panMove(DragUpdateDetails d) {
    if (_pulling && _closing) return _pullTo(_pullDy + d.delta.dy);
    if (!_dragging) return;
    // the surface stays under the finger: a finger's width across the disc is that angle on the ball
    final r = math.max(_radius, 1.0);
    _rawX -= d.delta.dx / r;
    _rawY -= d.delta.dy / r;
    _ax.value = _band(_rawX, _maxX);
    _ay.value = _band(_rawY, _maxY);
  }

  void _panEnd(DragEndDetails d) {
    if (_pulling && _closing) return _pullEnd(d.velocity.pixelsPerSecond.dy);
    if (!_dragging) return;
    _dragging = false;
    final r = math.max(_radius, 1.0), v = d.velocity.pixelsPerSecond;
    final vx = -v.dx / r, vy = -v.dy / r;
    // it glides on a little with the finger's speed, and never past its limit
    const glide = .995 / (1 - .995) / 1000;
    _spin(_ax, (_rawX + vx * glide).clamp(-_maxX, _maxX), vx);
    _spin(_ay, (_rawY + vy * glide).clamp(-_maxY, _maxY), vy);
  }

  /// The wallpaper button, or its tip: Android's own preview opens, and the hint has done its work.
  void _wall() {
    Haptics.play('light');
    Wallpaper.i.hintDone();
    Wallpaper.i.open();
  }

  @override
  void dispose() {
    widget.info.removeListener(_onInfo);
    if (MoonCloseUp._live == this) MoonCloseUp._live = null;
    _untouched();
    if (!_gone) {
      MoonCloseUp._up = false;
      // the route was taken away from outside: give Today its moon back
      final orb = widget.orb;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (orb.mounted) orb.away = false;
      });
    }
    _z.dispose();
    _ax.dispose();
    _ay.dispose();
    _fade.dispose();
    _loaded.dispose();
    _shader?.dispose();
    _sun?.dispose();
    _fine?.albedo.dispose();
    _fine?.relief.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.sky, mq = MediaQuery.of(context), zh = Lang.of(context);
    if (!widget.orb.mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _to = 0;
        _leave();
      });
      return const SizedBox.shrink();
    }
    _measure();
    // sunrise came while the close-up was open
    _askSun();
    final sunny = widget.orb.widget.moon < .5;
    final top = math.max(mq.padding.top, 14.0) + 4, bottom = math.max(mq.padding.bottom, 16.0) + 20;
    // at first light and at dusk Today is a light screen with dark words; the close-up is always the dark, so its words
    // and glass are the night's whatever the sky
    final ink = c.dark ? c.ink : SkyTheme.first.ink, ink2 = c.dark ? c.ink2 : SkyTheme.first.ink2, glass = c.dark ? c.glass : SkyTheme.first.glass;
    // 轻伴's moon clock: its words, where they stand this minute, and whether the buttons have stepped back
    final still = _info.still, drift = still?.drift ?? Offset.zero, quiet = still != null && _quiet;
    final MoonSpot? spot = still == null ? _info.spot : (place: still.place, turn: still.turn);
    final hintLine = AnimatedOpacity(
      // gone, it is not read out either
      opacity: MoonCloseUp._turned || quiet ? 0 : 1,
      duration: Duration(milliseconds: _reduce ? 1 : 300),
      child: Text(
        sunny ? (zh ? '拖动太阳，转着看' : 'Drag to turn the Sun') : (zh ? '拖动月亮，转着看' : 'Drag to turn the Moon'),
        key: const ValueKey('moonHint'),
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: ink2, height: 1.3, letterSpacing: -.08),
      ),
    );
    // the words come in once the moon is most of the way there, and are the first to go
    final words = AnimatedBuilder(
      animation: _z,
      builder: (context, child) {
        final o = _z.value >= 1 ? 1.0 : ((_z.value - .55) / .45).clamp(0.0, 1.0);
        return IgnorePointer(
          ignoring: o < .5 || _to == 0,
          child: Opacity(opacity: o, child: child),
        );
      },
      child: Stack(
        children: [
          // a plain dark veil under the time, so it reads over a lit part of the Moon as well as over the dark
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            // 轻伴's moon clock stands taller than the time did, and by day it stands on the Sun: a taller, earlier veil
            height: bottom + (still != null ? 340 : 190),
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: still != null
                      ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00060918), Color(0xA6060918), Color(0xE0060918)], stops: [0, .42, 1])
                      : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00060918), Color(0xB3060918), Color(0xD9060918)], stops: [0, .55, 1]),
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            top: top,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Semantics(
                    container: true,
                    button: spot != null,
                    label: spot == null ? null : (zh ? '${spot.place.isEmpty ? '' : '${spot.place}，'}${spot.turn}。打开说明。' : '${spot.place.isEmpty ? '' : '${spot.place}, '}${spot.turn}. Opens an explanation.'),
                    excludeSemantics: spot != null,
                    onTap: spot != null ? MoonCloseUp.onPlace : null,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onTap: spot != null
                          ? () {
                              Haptics.play('light');
                              MoonCloseUp.onPlace?.call();
                            }
                          : null,
                    child: Transform.translate(
                      offset: drift,
                      child: Glass(
                        key: const ValueKey('moonPill'),
                        color: glass,
                        radius: BorderRadius.circular(999),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: EdgeInsets.symmetric(horizontal: spot != null ? 16 : 14),
                          // as wide as its words, like Today's own pills
                          child: Align(
                            widthFactor: 1,
                            heightFactor: 1,
                            child: spot != null
                                ? MediaQuery.withClampedTextScaling(
                                    maxScaleFactor: 1.3,
                                    child: StillPill(spot, ink: ink, ink2: ink2),
                                  )
                                : Text(
                                    _info.pill,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: ink, height: 1.2, letterSpacing: -.1, fontFeatures: const [FontFeature.tabularFigures()]),
                                  ),
                          ),
                        ),
                      ),
                    ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // the buttons stay together at the right edge; on 轻伴's moon clock they step back when left alone
                IgnorePointer(
                  ignoring: quiet,
                  child: AnimatedOpacity(
                    key: const ValueKey('moonButtons'),
                    opacity: quiet ? 0 : 1,
                    duration: Duration(milliseconds: _reduce ? 1 : 420),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Android: make this the phone's wallpaper (Tengbo, 2026-12-11: "when we pull down the sun or moon, they
                        // have an option to choose if they want to make it as a live wallpaper ... on the top right corner").
                        // It opens Android's own preview, which has the Set wallpaper button; filled once it is the wallpaper
                        if (Wallpaper.i.ready) ...[
                          ListenableBuilder(
                            listenable: Wallpaper.i,
                            builder: (context, _) => Semantics(
                              container: true,
                              button: true,
                              label: Wallpaper.i.on ? (zh ? '月亮壁纸，已开启' : 'Moon wallpaper, on') : (zh ? '设为月亮壁纸' : 'Set as Moon wallpaper'),
                              excludeSemantics: true,
                              child: GestureDetector(
                                key: const ValueKey('moonWall'),
                                behavior: HitTestBehavior.opaque,
                                onTap: _wall,
                                // the hint: a ring that flashes twice round the button, with the tip under it
                                child: HintGlow(
                                  on: Wallpaper.i.hintOn,
                                  ink: ink,
                                  calm: _reduce,
                                  out: 5,
                                  child: Glass(
                                    color: glass,
                                    radius: BorderRadius.circular(999),
                                    child: SizedBox(
                                      width: 44,
                                      height: 44,
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          LineIcon(LineIcon.wallpaper, size: 22, stroke: 1.9, color: ink),
                                          if (Wallpaper.i.on) LineIcon(LineIcon.wallpaperOn, key: const ValueKey('moonWallOn'), size: 22, stroke: 1.9, color: ink, fill: true),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Semantics(
                          container: true,
                          button: true,
                          label: zh ? '关闭' : 'Close',
                          excludeSemantics: true,
                          child: GestureDetector(
                            key: const ValueKey('moonClose'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              Haptics.play('light');
                              _go(0);
                            },
                            child: Glass(
                              color: glass,
                              radius: BorderRadius.circular(999),
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: Center(child: LineIcon(LineIcon.close, size: 22, stroke: 2, color: ink)),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Android, until it has been closed or used or the Moon is the wallpaper: Apple's tip under the wallpaper
          // button, its arrow at the button's middle (Tengbo picked "A · A tip under the button" plus the ring, 2026-12-11)
          if (Wallpaper.i.ready)
            ListenableBuilder(
              listenable: Wallpaper.i,
              builder: (context, _) {
                if (!Wallpaper.i.hintOn || quiet) return const SizedBox.shrink();
                final tipW = math.min(264.0, mq.size.width - 32);
                return Positioned(
                  right: 16,
                  // 8 pt under the buttons, so the arrow's point stays clear of the ring
                  top: top + 44 + 8,
                  width: tipW,
                  child: HintTip(
                    key: const ValueKey('hintWall'),
                    c: c.dark ? c : SkyTheme.first,
                    title: zh ? '动态月亮壁纸' : 'Live Moon wallpaper',
                    message: zh ? '把断食进度放上锁屏和桌面。' : 'Your fast, live on your lock and home screen.',
                    // the button's middle: Close (44) and the 8 pt between them lie to its right
                    arrowX: tipW - (44 + 8 + 22),
                    onTap: _wall,
                    onClose: () {
                      Haptics.play('light');
                      Wallpaper.i.hintDone();
                    },
                  ),
                );
              },
            ),
          Positioned(
            left: 24,
            right: 24,
            bottom: bottom,
            child: IgnorePointer(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_info.greet.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        _info.greet,
                        key: const ValueKey('moonGreet'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                          color: Color(0xFFFFD27A),
                          shadows: [Shadow(color: Color(0xFF0E1430), blurRadius: 12)],
                        ),
                      ),
                    ),
                  if (still != null)
                    Transform.translate(
                      offset: drift,
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.3,
                        child: StillSay(still, ink: ink, ink2: ink2, hint: hintLine),
                      ),
                    )
                  else ...[
                    Semantics(
                      container: true,
                      label: '${_info.cap}, ${_info.spoken}',
                      excludeSemantics: true,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _info.cap,
                            key: const ValueKey('moonCap'),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: ink2, height: 1.3, letterSpacing: .15),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _info.time,
                              key: const ValueKey('moonTime'),
                              maxLines: 1,
                              style: TextStyle(fontSize: 44, fontWeight: FontWeight.w300, color: ink, height: 1, letterSpacing: -1.4, fontFeatures: const [FontFeature.tabularFigures()]),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    hintLine,
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) _go(0);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Color(0x00000000),
          systemNavigationBarColor: Color(0x00000000),
          systemNavigationBarContrastEnforced: false,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: sunny ? (zh ? '太阳特写' : 'The sun, close up') : (zh ? '月亮特写' : 'The moon, close up'),
          onDismiss: () => _go(0),
          child: FadeTransition(
            opacity: _fade,
            // going back, it takes no touch: Today under it has them (see _unpage)
            child: IgnorePointer(
              ignoring: _to == 0,
              child: Listener(
                onPointerDown: (e) {
                  _down = e.position;
                  // 轻伴's moon clock: any touch brings the buttons back and keeps the screen on
                  _downQuiet = quiet;
                  if (still != null) _touched();
                },
                child: GestureDetector(
                  key: const ValueKey('moonCloseUp'),
                  behavior: HitTestBehavior.opaque,
                  // a screen reader closes with the Close button or its own back gesture, not by tapping the picture
                  excludeFromSemantics: true,
                  onTap: () {
                    // the tap that brought the buttons back does not also close the clock
                    if (_downQuiet) return;
                    Haptics.play('light');
                    _go(_to == 0 ? 1 : 0);
                  },
                  onPanStart: _panStart,
                  onPanUpdate: _panMove,
                  onPanEnd: _panEnd,
                  onPanCancel: () => _panEnd(DragEndDetails()),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RepaintBoundary(child: CustomPaint(painter: _MoonPainter(this, Listenable.merge([_z, _ax, _ay, _loaded, widget.orb.frame])))),
                      if (_info.lantern && !sunny)
                        AnimatedBuilder(
                          key: const ValueKey('moonLanterns'),
                          animation: _z,
                          builder: (context, child) => Opacity(opacity: ((_z.value - .35) / .5).clamp(0.0, 1.0), child: child),
                          child: SkyLanterns(still: _reduce),
                        ),
                      words,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoonPainter extends CustomPainter {
  final _MoonCloseUpState s;
  _MoonPainter(this.s, Listenable repaint) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final orb = s.widget.orb;
    if (!orb.mounted) return;
    final w = orb.widget, sky = s.widget.sky, z = s._z.value, k = z.clamp(0.0, 1.0), from = s._from;
    // 元宵 night: the light grows to a full moon on the way up, and goes back to the fast's own on the way down
    final full = s._info.lantern && w.moon >= .5;
    final u0 = ((z - .08) / .54).clamp(0.0, 1.0);
    final p = full ? ui.lerpDouble(orb.shownP.clamp(0.0, 1.0), 1, u0 * u0 * (3 - 2 * u0))! : orb.shownP.clamp(0.0, 1.0);
    final d = moonDisc(z, from.center, from.width * 84 / 236, size, p, w.wane && !full, w.moon);
    MoonCloseUp.lastDisc = d;
    // on the way back the turn eases out with the size, so the moon lands facing as Today shows it
    final ax = s._ax.value * k, ay = s._ay.value * k;
    MoonCloseUp.lastTurn = Offset(ax, ay);
    final area = Offset.zero & size;
    // the night closes over Today early, in the first third of the way, so Today's words are never read through the
    // growing moon; it is deeper than Today's own night, so the Moon is the brightest thing there. A light sky (the
    // moon is still there for 20 minutes after sunrise and before sunset) is taken down to dusk, keeping its colour
    final veil = Curves.easeOut.transform((z / .35).clamp(0.0, 1.0));
    // and the light turns from Today's wedge into a real phase while the moon is still on its way
    final u = ((z - .08) / .54).clamp(0.0, 1.0), light = u * u * (3 - 2 * u);
    const deep = Color(0xFF02030A);
    canvas.drawRect(
      area,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, size.height), [
          Color.lerp(sky.sky, deep, sky.dark ? .45 : .74)!.withValues(alpha: veil),
          Color.lerp(sky.sky2, deep, sky.dark ? .3 : .62)!.withValues(alpha: veil),
        ]),
    );
    final sh = s._shader, a = orb.assets;
    if (sh == null || a == null) return;
    final side = d.r * 236 / 84, fine = k > .12 ? s._fine : null;
    final sun = (k > .12 ? s._sun : null) ?? a.sun;
    MoonCloseUp.lastSun = sun != null && sun == s._sun ? 1 : 0;
    MoonCloseUp.lastInk = w.ink ? 1 - light : 0;
    paintOrb(
      canvas,
      area,
      sh,
      fine?.albedo ?? a.albedo,
      fine?.relief ?? a.relief,
      org: d.c - Offset(side / 2, side / 2),
      side: side,
      p: p,
      wane: w.wane && !full,
      moon: w.moon,
      night: orb.night,
      // Today's glow says how far the fast is; round the large Sun it is simply the Sun's own, and the Moon has none
      glow: ui.lerpDouble(orb.glow, (1 - w.moon) * .8, light)!,
      halo: orb.halo,
      tiltX: orb.tiltX * math.pi / 180 * 1.6 * (1 - k) + ax,
      tiltY: orb.tiltY * math.pi / 180 * 1.6 * (1 - k) + ay,
      lx: orb.lx,
      ly: orb.ly,
      t: 0,
      k: light,
      sun: sun,
      sk: 1,
      // 轻伴's 节后轻断季 (Tengbo picked "甲 下拉时画变成真月", 2026-12-11): Today's painted moon and sun (gold and 朱砂 since 0.302.0) turn into the
      // real Moon and Sun while they grow (the shader fades the ink out with uK, so the light and the surface turn
      // together), and back into the painting on the way down
      ink: w.ink ? 1 : 0,
      // 轻伴's soft wedge stays soft while the ball grows (the shader fades it out with uK too)
      soft: w.soft ? 1 : 0,
    );
  }

  @override
  bool shouldRepaint(_MoonPainter o) => false;
}
