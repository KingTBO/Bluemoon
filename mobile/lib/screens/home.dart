import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../core/edition.dart';
import '../native/device.dart';
import '../ui/native_tab_bar.dart';
import '../native/haptics.dart';
import '../state/store.dart';
import '../state/ram.dart';
import '../state/season.dart';
import '../ui/icons.dart';
import '../ui/ph.dart';
import '../ui/l10n.dart';
import '../ui/sky.dart';
import '../ui/spring_icons.dart';
import '../ui/tab_swipe.dart';
import '../ui/theme.dart';
import '../ui/toast.dart';
import '../ui/today_parts.dart';
import 'days.dart';
import 'friends.dart';
import 'friends_hero.dart';
import '../state/friends.dart';
import 'me.dart';
import 'setup.dart';
import 'today.dart';
import '../ui/platform_look.dart';
import '../core/now.dart';

/// The app's frame: the four tabs and the floating glass tab bar (the web app's .tabs).
/// On Today the bar takes the sky's colours; on the other tabs the system's.
class Home extends StatefulWidget {
  final Store store;
  const Home({super.key, required this.store});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  int tab = 0;
  Timer? _t;
  String _sky = 'night';
  bool _setupUp = false; // setup shows over the app until its sun has landed on Today
  // Open Bluemoon was tapped: the tab bar goes up under the setup layer, which still covers it for the first 600 ms, so
  // the bar is there when Today shows through. Before, it was put up only once setup was gone, a second after the tap,
  // and Apple's own bar (a native view) needs a moment more, so the four tabs arrived after Today (Tengbo, 2026-12-21).
  bool _setupLeaving = false;
  bool get _bars => !_setupUp || _setupLeaving;

  // The tab bar keeps its full size while a page scrolls, on every phone. It used to shrink to a pill of icons on the way
  // down; Tengbo found that buggy and packed on the iPhone and had it taken out (2026-11-29).
  void _go(int i) {
    tab = i;
    // a tapped tab is there at once, also when a swipe was still settling
    if (_sw.isAnimating || _sw.value != 0) {
      _sw.stop();
      _sw.value = 0;
    }
    _near = _pos;
  }

  // ---------- swiping between the tabs (Tengbo, 2026-12-02) ----------
  // The pages lie side by side in the tab bar's order and follow the finger one to one. [_sw] is how far the pages are
  // from the chosen tab, in pages: 0 at rest, -.3 with the tab before it a third of the way in. Letting go carries the
  // finger's speed into one spring (no bounce), which lands on the page the swipe was heading for. A finger can catch the
  // pages again at any moment. Past the first and the last tab the page gives a little and comes back.
  late final AnimationController _sw = AnimationController.unbounded(vsync: this)..addListener(_swTick);
  List<int> _slots = const [0, 1, 2, 3]; // the tabs on show, in the bar's order (Friends is left out for some)
  bool _dragging = false;
  double _raw = 0; // where the finger has pulled the pages to, before the give at the two ends
  double _rdx = 0; // with Reduce Motion: how far the finger has gone, while the pages stay still
  int _near = 0; // the slot that fills most of the screen; the bar shows it as chosen
  double _wide = 0; // the frame's own width: one page

  int get _pos => math.max(0, _slots.indexOf(tab));
  double get _at => _pos + _sw.value;
  static const _give = .55;
  static double _band(double x) => x * _give / (1 + _give * x);
  static double _unband(double b) => b / (_give * (1 - math.min(b, .95)));
  static final _spring = SpringDescription.withDampingRatio(mass: 1, stiffness: 260, ratio: 1);

  /// One soft tick as a page takes over the screen, on the frame the bar's chosen tab changes.
  void _swTick() {
    final n = _at.round().clamp(0, _slots.length - 1);
    if (n == _near) return;
    _near = n;
    if (_dragging || _sw.isAnimating) Haptics.play('select');
  }

  void _swipeStart() {
    if (_setupUp || !mounted) return;
    _dragging = true;
    _rdx = 0;
    _sw.stop();
    final p = _at, last = _slots.length - 1.0;
    _raw = p < 0 ? -_unband(-p) : (p > last ? last + _unband(p - last) : p);
  }

  void _swipeMove(double dx) {
    if (!_dragging || !mounted) return;
    final mq = MediaQuery.of(context), w = _wide;
    if (mq.disableAnimations || w <= 0) {
      _rdx += dx;
      return;
    }
    _raw -= dx / w;
    final last = _slots.length - 1.0;
    final p = _raw < 0 ? -_band(-_raw) : (_raw > last ? last + _band(_raw - last) : _raw);
    _sw.value = p - _pos;
  }

  void _swipeEnd(double vx) {
    if (!_dragging || !mounted) return;
    _dragging = false;
    final mq = MediaQuery.of(context), w = _wide, last = _slots.length - 1;
    if (mq.disableAnimations || w <= 0) {
      // Reduce Motion: nothing slides; a clear swipe changes the tab at once
      final go = _rdx.abs() > 60 || (vx.abs() > 450 && vx * _rdx > 0 && _rdx.abs() > 12);
      final to = (_pos + (go ? (_rdx > 0 ? -1 : 1) : 0)).clamp(0, last);
      if (to != _pos) {
        Haptics.play('select');
        setState(() => _go(_slots[to]));
      }
      return;
    }
    // where the swipe would come to rest by itself (Apple's scroll deceleration), kept to the two pages on screen
    final p = _at, rest = p - (vx / 1000 * .998 / (1 - .998)) / w;
    final lo = p.floor().clamp(0, last), hi = p.ceil().clamp(0, last);
    final to = rest.round().clamp(lo, hi);
    if (_slots[to] != tab) setState(() => tab = _slots[to]);
    final off = p - to, over = p < 0 || p > last;
    _sw.value = off;
    if (off == 0) return;
    _sw
        .animateWith(SpringSimulation(_spring, off, 0, over ? 0 : -vx / w, tolerance: const Tolerance(distance: .0005, velocity: .005)))
        .whenCompleteOrCancel(() {
      if (mounted && !_dragging && !_sw.isAnimating) _sw.value = 0;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final nowMs = Now.ms();
    _sky = SkyNow.of(widget.store, nowMs).sky.id;
    // opened from a friend's invite link: the app starts on Friends, with the group ready to join (the web app's landTab)
    if (widget.store.onboarded && _invite) tab = 2;
    _near = tab;
    _t = Timer.periodic(const Duration(seconds: 10), (_) => _check());
    widget.store.cloud.say.addListener(_said);
    widget.store.friends.addListener(_frSaid);
    widget.store.goTab = (i) {
      if (mounted) setState(() => _go(i));
    };
  }

  bool get _invite => widget.store.friends.enabled && widget.store.friends.joinCode.isNotEmpty;

  /// 轻伴's Friends under its term's painting (0.344.0): the page's foot is its paper, dark under a dark sky and cream under a
  /// light one whatever the phone's own mode is, so the bar over it takes the paper's colours. Not over the cards of two
  /// or more groups, which stand on the phone's own ground.
  FrHeroLook? _frLook(BuildContext context, bool dim) {
    final f = widget.store.friends, now = Friends.clock();
    if (!f.enabled || !FrHero.show(context, widget.store, now) || !(f.view != null || !f.signedIn || f.groups.isEmpty)) return null;
    return FrHeroLook.of(widget.store, now, dim: dim);
  }

  bool? _frPaper; // null: no painting; else whether its paper is the dark one

  void _frSaid() {
    if (!mounted) return;
    if (_frLook(context, _dim)?.dark != _frPaper) setState(() {});
  }

  /// A line from sign-in or backup ("Signed in.", "Couldn't back up..."), shown as a toast wherever the person is.
  void _said() {
    final v = widget.store.cloud.say.value;
    if (v == null || !mounted) return;
    widget.store.cloud.say.value = null;
    Toast.show(context, Lang.of(context) ? v.$2 : v.$1);
  }

  void _check() {
    final k = SkyNow.of(widget.store, Now.ms()).sky.id;
    if (!mounted) return;
    // the sky follows the sun's height: a new look only once it is a step the eye could begin to see
    if (k != _sky || !_look.paper && SkyTheme.gap(_look, SkyNow.look(widget.store, Now.ms(), dim: _dim)) >= 3 || _frLook(context, _dim)?.dark != _frPaper) setState(() => _sky = k);
  }

  /// Today's sky as it is shown, and whether it is the dimmed one of a phone in dark mode.
  late SkyTheme _look;
  bool _dim = false, _looked = false;
  Duration _fade = Duration.zero;

  /// The sky for this moment. While the sun climbs or sinks it changes by steps too small to see, with no animation; a
  /// step that could be seen (the quick minutes round dawn and dusk, opened after hours, another city, light and dark,
  /// the words turning from white to dark, 轻伴's paper) cross-fades.
  SkyTheme _lookNow(int now, bool dim, bool paper) {
    _dim = dim;
    final next = paper ? SkyTheme.spring(_sky) : SkyNow.look(widget.store, now, dim: dim);
    if (!_looked) {
      _looked = true;
      return _look = next;
    }
    final g = SkyTheme.gap(_look, next);
    if (g < 3) return _look;
    _fade = Duration(milliseconds: g > 5 ? 1200 : 0);
    return _look = next;
  }

  // The iPhone's status bar (time, signal, battery). Tengbo found on 2026-11-29 that in dark mode, coming back to the app
  // turned it black until another tab was opened: iOS had reset it while the app was away, and Flutter only sends a style
  // when it changes, so the same style was never sent again. Coming back (or the phone switching light and dark), the
  // last style is forgotten with a placeholder iOS ignores, and the next frame sends the screen's real style again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // a new visit: Today's next first-time hint may show now
      widget.store.visitAt = Now.ms();
      _restyle();
    }
  }

  @override
  void didChangePlatformBrightness() => _restyle();

  void _restyle() {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    void again() {
      if (!mounted) return;
      // no statusBarBrightness: iOS leaves the bar as it is; it only makes the next real style count as new
      SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Color(0x01000000)));
      WidgetsBinding.instance.scheduleFrame();
    }

    again();
    // iOS can reset the bar a moment after the app is back, as its light and dark snapshots settle
    Timer(const Duration(milliseconds: 350), again);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.store.cloud.say.removeListener(_said);
    widget.store.friends.removeListener(_frSaid);
    widget.store.goTab = null;
    _t?.cancel();
    _sw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context);
    String l(String en, String z) => zh ? z : en;
    final nowMs = Now.ms();
    _sky = SkyNow.of(widget.store, nowMs).sky.id;
    // 轻伴's 节后轻断季 (0.211.0): Today's sky is paper for the season; the cross-fade below carries it in and out
    final paper = isChina && widget.store.springLook(TodayScreen.clock());
    if (!widget.store.onboarded && !_setupUp) {
      _setupUp = true;
      tab = 0;
    }
    return TabSwipe(
      start: _swipeStart,
      move: _swipeMove,
      end: _swipeEnd,
      child: TweenAnimationBuilder<SkyTheme>(
      tween: SkyTween(end: _lookNow(nowMs, pal.dark, paper)),
      duration: _fade,
      curve: Curves.ease,
      builder: (context, sky, _) {
        // the bar's colours over the sky (Today) and over the system's background (the other tabs)
        final _Bar skyBar = (ink2: sky.ink2, sel: sky.tabSel, fill: sky.tabFill, glass: sky.glass, ink: sky.ink);
        final _Bar palBar = (ink2: pal.label2, sel: pal.label, fill: pal.fill2, glass: pal.card.withValues(alpha: .72), ink: pal.label);
        final moonIcon = _sky == 'night' || _sky == 'first' || _sky == 'evening';
        final frLook = _frLook(context, pal.dark);
        _frPaper = frLook?.dark;
        final _Bar? frBar = frLook == null ? null : (ink2: frLook.ink.withValues(alpha: .64), sel: frLook.ink, fill: frLook.ink.withValues(alpha: .1), glass: frLook.paper.withValues(alpha: .72), ink: frLook.ink);
        final daysSky = newDays && !widget.store.ramMode(TodayScreen.clock()) && DaysOnSky.at(context, widget.store, TodayScreen.clock());
        // 轻伴's 节后轻断季 (0.213.0, Tengbo picked "甲 吉祥四物"): the four icons change with the paper, and Today keeps its sun by
        // day and moon by night ("今天 我觉得还是要以日月区分开来")
        String springKind(int i) => switch (i) { 0 => moonIcon ? 'moon' : 'sun', 1 => 'days', 2 => 'friends', _ => 'me' };
        Widget tabIcon(int i, String icon, bool sel, Color color) => paper
            ? SpringTabIcon(springKind(i), key: ValueKey('springIcon$i'), on: sel, color: color)
            // 轻伴's are Phosphor's (lib/ui/ph.dart): the chosen tab's icon is the filled drawing
            : LineIcon(icon, size: 24, stroke: sel ? 2.1 : 1.7, color: color, fill: sel && icon.startsWith('@'));
        // the Friends tab is not there at all for anyone who answered the eating-disorder question (the web app's F.available)
        final fr = widget.store.friends.enabled;
        if (!fr && tab == 2) tab = 0;
        final tabs = [
          (i: 0, icon: moonIcon ? Ph.cn(Ph.moon, LineIcon.moon) : Ph.cn(Ph.sun, LineIcon.sun), label: l('Today', '今天')),
          (i: 1, icon: Ph.cn(Ph.calendar, LineIcon.days), label: widget.store.ramMode(TodayScreen.clock()) ? l('Moons', '月相') : l('Days', '日子')),
          if (fr) (i: 2, icon: Ph.cn(Ph.users, LineIcon.friends), label: l('Friends', dz('朋友'))),
          (i: 3, icon: Ph.cn(Ph.userCircle, LineIcon.me), label: l('Me', '我的')),
        ];
        _slots = [for (final tb in tabs) tb.i];
        final mq = MediaQuery.of(context);
        // The four pages are made here, once per build of the frame, and only moved while a finger swipes between them.
        final pages = <Widget>[
          TodayScreen(store: widget.store),
          DaysScreen(store: widget.store, visible: tab == 1, onGoToday: () => setState(() => _go(0))),
          ColoredBox(color: pal.bg, child: FriendsScreen(store: widget.store, visible: tab == 2)),
          MeScreen(store: widget.store),
        ];
        return LayoutBuilder(builder: (context, frame) {
        final wide = _wide = frame.maxWidth;
        return AnimatedBuilder(
          animation: _sw,
          builder: (context, _) {
        // where the pages are, in pages from Today; the tab that fills most of the screen is the bar's chosen one
        final at = _at, pos = at.round().clamp(0, tabs.length - 1), shown = tabs[pos].i;
        final today = (1 - at.abs()).clamp(0.0, 1.0); // how much of Today is on screen
        // 轻伴's Days stands on Today's sky too (0.332.0), so the bar keeps the sky's colours there and gives them up
        // only towards the page after it
        final onSky = daysSky ? (at <= 1 ? 1.0 : (2 - at).clamp(0.0, 1.0)) : today;
        final onToday = onSky > .5;
        // how much of Friends is on screen, when it stands under its painting
        final frAt = _slots.indexOf(2), onFr = frBar == null || frAt < 0 ? 0.0 : (1 - (at - frAt).abs()).clamp(0.0, 1.0);
        final bar = frBar == null ? _mix(palBar, skyBar, onSky) : _mix(_mix(palBar, skyBar, onSky), frBar, onFr);
        final _Bar barNow = onFr > .5 ? frBar! : (onToday ? skyBar : palBar);
        Widget page(int id) {
          final k = _slots.indexOf(id), d = k < 0 ? 9.0 : k - at, hidden = d.abs() >= 1;
          return Positioned.fill(
            key: ValueKey('page$id'),
            child: Offstage(
              offstage: hidden,
              child: TickerMode(
                enabled: !hidden,
                // each page is its own layer, so a swipe only moves two finished pictures
                child: Transform.translate(offset: Offset(hidden ? 0 : d * wide, 0), child: RepaintBoundary(child: pages[id])),
              ),
            ),
          );
        }

        // Days and Me have no style of their own: the status bar follows light and dark (Today, Friends and setup set theirs)
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: const Color(0x00000000),
            systemNavigationBarColor: const Color(0x00000000),
            systemNavigationBarContrastEnforced: false,
            statusBarIconBrightness: pal.dark ? Brightness.light : Brightness.dark,
            statusBarBrightness: pal.dark ? Brightness.dark : Brightness.light,
            systemNavigationBarIconBrightness: pal.dark ? Brightness.light : Brightness.dark,
          ),
          child: SkyScope(
            c: sky,
            // behind the pages: what shows when the first or the last page is pulled past its end (Today's own sky, or the
            // system's background)
            child: DecoratedBox(
              decoration: onToday
                  ? BoxDecoration(gradient: sky.gradient)
                  : BoxDecoration(color: pal.bg),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      key: const ValueKey('tabSwipe'),
                      behavior: HitTestBehavior.translucent,
                      onHorizontalDragStart: _setupUp ? null : (_) => _swipeStart(),
                      onHorizontalDragUpdate: _setupUp ? null : (d) => _swipeMove(d.delta.dx),
                      onHorizontalDragEnd: _setupUp ? null : (d) => _swipeEnd(d.velocity.pixelsPerSecond.dx),
                      onHorizontalDragCancel: _setupUp ? null : () => _swipeEnd(0),
                      child: Stack(children: [for (var i = 0; i < 4; i++) page(i)]),
                    ),
                  ),
                  // iOS 26 and later: Apple's own tab bar in Liquid Glass, with Apple's lens under a finger (lib/ui/native_tab_bar.dart).
                  // It sits at the very foot of the screen and draws its own floating capsule above the home indicator.
                  if (Device.liquidGlass && _bars)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      // under the leaving setup layer it is only looked at: no tab changes until setup is gone
                      child: IgnorePointer(
                        ignoring: _setupUp,
                        child: NativeTabBar(
                        tabs: [
                          for (final tb in tabs)
                            (
                              id: tb.i,
                              title: tb.label,
                              // in the season, template pictures from the asset catalog (img:, drawn by tool/spring_tab_icons.mjs)
                              // 轻伴 outside the season: Phosphor's, the same way (tool/ph_tab_icons.mjs)
                              symbol: paper
                                  ? 'img:${SpringTabIcon.asset(springKind(tb.i), on: false)}'
                                  : isChina
                                  ? 'img:${Ph.tabAsset(springKind(tb.i), on: false)}'
                                  : switch (tb.i) {
                                      0 => moonIcon ? 'moon' : 'sun.max',
                                      1 => 'calendar',
                                      2 => 'person.2',
                                      _ => 'person.crop.circle',
                                    },
                              selectedSymbol: paper
                                  ? 'img:${SpringTabIcon.asset(springKind(tb.i), on: true)}'
                                  : isChina
                                  ? 'img:${Ph.tabAsset(springKind(tb.i), on: true)}'
                                  : switch (tb.i) {
                                      0 => moonIcon ? 'moon.fill' : 'sun.max.fill',
                                      1 => 'calendar',
                                      2 => 'person.2.fill',
                                      _ => 'person.crop.circle.fill',
                                    },
                            ),
                        ],
                        selected: shown,
                        // Apple's bar is told only when something changes, so its colours switch as a page takes over
                        tint: barNow.sel,
                        dark: barNow.ink.computeLuminance() > .5,
                        onSelect: (i) {
                          if (i == tab && _sw.value == 0) return;
                          Haptics.play('select');
                          setState(() => _go(i));
                        },
                      ),
                      ),
                    ),
                  // Older iPhones: the app's own floating glass bar, 12 above the foot of the screen on the side margins.
                  if (!Device.liquidGlass && !androidLook)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 12 + mq.padding.bottom,
                      height: 64,
                      child: RepaintBoundary(
                        child: LayoutBuilder(
                          builder: (context, room) {
                            const h = 64.0, pad = 6.0, slotH = h - 2 * pad;
                            final fullW = room.maxWidth - 32;
                            return Align(
                              alignment: Alignment.bottomCenter,
                              child: SizedBox(
                                width: fullW,
                                height: h,
                                child: Glass(
                                  key: const ValueKey('tabBar'),
                                  color: bar.glass,
                                  blur: 24,
                                  saturate: 1.8,
                                  radius: BorderRadius.circular(999),
                                  edge: bar.ink.withValues(alpha: .14),
                                  shadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 24, offset: Offset(0, 8))],
                                  child: LayoutBuilder(
                                    builder: (context, b) {
                                      final w = (b.maxWidth - 2 * pad) / tabs.length;
                                      return Stack(
                                        children: [
                                          // the pill glides between tabs on the web app's spring
                                          TweenAnimationBuilder<double>(
                                            tween: Tween(end: pos.toDouble()),
                                            duration: mq.disableAnimations ? Duration.zero : const Duration(milliseconds: 550),
                                            curve: const _Spring(),
                                            builder: (context, at, _) => Positioned(
                                              left: pad + w * at,
                                              top: pad,
                                              width: w,
                                              height: slotH,
                                              child: AnimatedContainer(
                                                key: const ValueKey('tabPill'),
                                                duration: const Duration(milliseconds: 300),
                                                decoration: BoxDecoration(color: bar.fill, borderRadius: BorderRadius.circular(999)),
                                              ),
                                            ),
                                          ),
                                          // the tabs sit exactly on the pill's track, so icon and label are centred in the pill; each takes taps
                                          // over the bar's whole height
                                          Positioned.fill(
                                            child: Row(
                                              children: [
                                                SizedBox(width: pad),
                                                for (final tb in tabs)
                                                  Expanded(
                                                    child: Semantics(
                                                      button: true,
                                                      selected: shown == tb.i,
                                                      label: tb.label,
                                                      excludeSemantics: true,
                                                      child: GestureDetector(
                                                        behavior: HitTestBehavior.opaque,
                                                        onTap: () {
                                                          if (tab == tb.i && _sw.value == 0) return;
                                                          Haptics.play('select');
                                                          setState(() => _go(tb.i));
                                                        },
                                                        child: Column(
                                                          key: ValueKey('tab${tb.i}'),
                                                          mainAxisAlignment: MainAxisAlignment.center,
                                                          children: [
                                                            tabIcon(tb.i, tb.icon, shown == tb.i, shown == tb.i ? bar.sel : bar.ink2),
                                                            const SizedBox(height: 1),
                                                            Text(
                                                              tb.label,
                                                              key: ValueKey('tabLabel${tb.i}'),
                                                              maxLines: 1,
                                                              style: TextStyle(
                                                                fontSize: zh ? 12 : 11,
                                                                fontWeight: FontWeight.w500,
                                                                height: 1.1,
                                                                letterSpacing: .1,
                                                                color: shown == tb.i ? bar.sel : bar.ink2,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                SizedBox(width: pad),
                                              ],
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  // Android: the bar is fixed to the foot of the screen, full width and solid (no glass), over the gesture strip.
                  // Icon over name on every tab; the chosen icon sits in a small pill that opens out from its centre.
                  if (androidLook && _bars)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        key: const ValueKey('tabBar'),
                        height: fixedTabBarH + mq.padding.bottom,
                        padding: EdgeInsets.only(bottom: mq.padding.bottom),
                        decoration: BoxDecoration(
                          color: Color.alphaBlend(bar.glass, Color.lerp(pal.bg, sky.sky2, onSky)!),
                          border: Border(top: BorderSide(color: bar.ink.withValues(alpha: .12), width: .5)),
                        ),
                        child: Row(
                          children: [
                            for (final tb in tabs)
                              Expanded(
                                child: Semantics(
                                  button: true,
                                  selected: shown == tb.i,
                                  label: tb.label,
                                  excludeSemantics: true,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      if (_setupUp || tab == tb.i && _sw.value == 0) return; // under the leaving setup layer it is only looked at
                                      Haptics.play('select');
                                      setState(() => _go(tb.i));
                                    },
                                    // icon over its name on every tab (Tengbo, 2 Dec 2026: testers wanted the names back); the
                                    // chosen icon sits in a pill that opens out from its centre, and its name takes the tint
                                    child: TweenAnimationBuilder<double>(
                                      tween: Tween(end: shown == tb.i ? 1 : 0),
                                      duration: mq.disableAnimations ? Duration.zero : const Duration(milliseconds: 320),
                                      curve: const Cubic(.2, 1, .3, 1),
                                      builder: (context, v, _) => Column(
                                        key: ValueKey('tab${tb.i}'),
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          // the icon's own 24-point box is what lines up; the pill reaches 3 points past it above and below
                                          SizedBox(
                                            height: 24,
                                            child: Stack(
                                              alignment: Alignment.center,
                                              clipBehavior: Clip.none,
                                              children: [
                                                Positioned(
                                                  top: -3,
                                                  bottom: -3,
                                                  child: Container(
                                                    key: shown == tb.i ? const ValueKey('tabPill') : null,
                                                    width: 24 + 32 * v,
                                                    decoration: BoxDecoration(
                                                      color: bar.sel.withValues(alpha: .12 * v),
                                                      borderRadius: BorderRadius.circular(999),
                                                    ),
                                                  ),
                                                ),
                                                tabIcon(tb.i, tb.icon, shown == tb.i, shown == tb.i ? bar.sel : bar.ink2),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            tb.label,
                                            key: ValueKey('tabLabel${tb.i}'),
                                            maxLines: 1,
                                            overflow: TextOverflow.clip,
                                            softWrap: false,
                                            style: TextStyle(
                                              fontSize: zh ? 12 : 11,
                                              fontWeight: shown == tb.i ? FontWeight.w600 : FontWeight.w500,
                                              height: 1.1,
                                              letterSpacing: .1,
                                              color: shown == tb.i ? bar.sel : bar.ink2,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (_setupUp)
                    Positioned.fill(
                      // keyed, so the tab bar arriving under it as it leaves does not take its place in the list and
                      // rebuild setup from its first page
                      key: const ValueKey('setupLayer'),
                      child: SetupScreen(
                        key: const ValueKey('setup'),
                        store: widget.store,
                        onLeaving: () => setState(() => _setupLeaving = true),
                        onGone: () {
                          setState(() {
                            _setupUp = false;
                            _setupLeaving = false;
                          });
                          // set up from a friend's invite link: once the sun has landed on Today, Friends opens with the group to join
                          if (_invite) {
                            Timer(const Duration(milliseconds: 900), () {
                              if (mounted && _invite && tab != 2) setState(() => _go(2));
                            });
                          }
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
          },
        );
        });
      },
      ),
    );
  }
}

/// The tab bar's colours; they blend between the sky's set and the system's as Today slides in or out.
typedef _Bar = ({Color ink2, Color sel, Color fill, Color glass, Color ink});

_Bar _mix(_Bar a, _Bar b, double t) => t <= 0
    ? a
    : t >= 1
        ? b
        : (
            ink2: Color.lerp(a.ink2, b.ink2, t)!,
            sel: Color.lerp(a.sel, b.sel, t)!,
            fill: Color.lerp(a.fill, b.fill, t)!,
            glass: Color.lerp(a.glass, b.glass, t)!,
            ink: Color.lerp(a.ink, b.ink, t)!,
          );

/// The web app's springy tab pill: linear(0, .18 6%, .52 13%, .82 21%, 1.03 30%, 1.07 38%, 1.04 46%, 1.01 56%, .995 70%, 1).
class _Spring extends Curve {
  const _Spring();
  static const _p = [
    [0.0, 0.0],
    [.06, .18],
    [.13, .52],
    [.21, .82],
    [.30, 1.03],
    [.38, 1.07],
    [.46, 1.04],
    [.56, 1.01],
    [.70, .995],
    [1.0, 1.0],
  ];
  @override
  double transformInternal(double t) {
    for (var i = 1; i < _p.length; i++) {
      if (t <= _p[i][0]) {
        final a = _p[i - 1], b = _p[i];
        return a[1] + (b[1] - a[1]) * (t - a[0]) / (b[0] - a[0]);
      }
    }
    return 1;
  }
}
