import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;

import '../native/haptics.dart';
import '../state/store.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/sky.dart';
import '../ui/theme.dart';
import '../ui/toast.dart';
import '../ui/today_parts.dart';
import 'days.dart';
import 'friends.dart';
import 'me.dart';
import 'setup.dart';
import 'today.dart';

/// The app's frame: the four tabs and the floating glass tab bar (the web app's .tabs).
/// On Today the bar takes the sky's colours; on the other tabs the system's.
class Home extends StatefulWidget {
  final Store store;
  const Home({super.key, required this.store});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  Timer? _t;
  String _sky = 'night';
  bool _setupUp = false; // setup shows over the app until its sun has landed on Today

  // Scrolling down gives the screen to the content; scrolling up (or reaching the top) brings the tab bar back. The web
  // app's rule: 28 points down hides it, 12 up shows it, and within 24 of the top it always shows. Only a finger's
  // scroll counts: a scroll the app makes itself (bringing a day into view) leaves the bar alone.
  bool tabsOff = false;
  double _acc = 0;
  bool _finger = false;

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) {
      _finger = n.dragDetails != null;
      _acc = 0;
    } else if (n is UserScrollNotification) {
      if (n.direction != ScrollDirection.idle) _finger = true;
    } else if (n is ScrollUpdateNotification && _finger) {
      final m = n.metrics, y = m.pixels, d = n.scrollDelta ?? 0;
      if (y > m.maxScrollExtent + 1) return false; // the bounce past the end
      if (y < 24) { // near the top, or bouncing past it
        _acc = 0;
        _setTabs(false);
        return false;
      }
      if ((d > 0) != (_acc > 0)) _acc = 0;
      _acc += d;
      if (_acc > 28) {
        _setTabs(true);
      } else if (_acc < -12) {
        _setTabs(false);
      }
    }
    return false;
  }

  void _setTabs(bool off) {
    if (off != tabsOff) setState(() => tabsOff = off);
  }

  /// Any move to another tab, or to setup, brings the tab bar back: Today doesn't scroll, so a bar hidden on Me
  /// (Erase everything sits at the bottom of Me) would otherwise stay hidden for good.
  void _go(int i) {
    tab = i;
    tabsOff = false;
    _acc = 0;
    _finger = false;
  }

  @override
  void initState() {
    super.initState();
    _sky = SkyNow.of(widget.store, DateTime.now().millisecondsSinceEpoch).sky.id;
    // opened from a friend's invite link: the app starts on Friends, with the group ready to join (the web app's landTab)
    if (widget.store.onboarded && _invite) tab = 2;
    _t = Timer.periodic(const Duration(seconds: 10), (_) => _check());
    widget.store.cloud.say.addListener(_said);
    widget.store.goTab = (i) {
      if (mounted) setState(() => _go(i));
    };
  }

  bool get _invite => widget.store.friends.enabled && widget.store.friends.joinCode.isNotEmpty;

  /// A line from sign-in or backup ("Signed in.", "Couldn't back up..."), shown as a toast wherever the person is.
  void _said() {
    final v = widget.store.cloud.say.value;
    if (v == null || !mounted) return;
    widget.store.cloud.say.value = null;
    Toast.show(context, Lang.of(context) ? v.$2 : v.$1);
  }

  void _check() {
    final k = SkyNow.of(widget.store, DateTime.now().millisecondsSinceEpoch).sky.id;
    if (k != _sky && mounted) setState(() => _sky = k);
  }

  @override
  void dispose() {
    widget.store.cloud.say.removeListener(_said);
    widget.store.goTab = null;
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context);
    String l(String en, String z) => zh ? z : en;
    _sky = SkyNow.of(widget.store, DateTime.now().millisecondsSinceEpoch).sky.id;
    if (!widget.store.onboarded && !_setupUp) {
      _setupUp = true;
      _go(0);
    }
    return TweenAnimationBuilder<SkyTheme>(
      tween: SkyTween(end: SkyTheme.of(_sky)),
      duration: const Duration(milliseconds: 1200),
      curve: Curves.ease,
      builder: (context, sky, _) {
        final onToday = tab == 0;
        final bar = onToday
            ? (ink2: sky.ink2, sel: sky.tabSel, fill: sky.tabFill, glass: sky.glass, ink: sky.ink)
            : (ink2: pal.label2, sel: pal.label, fill: pal.fill2, glass: pal.card.withValues(alpha: .72), ink: pal.label);
        final moonIcon = _sky == 'night' || _sky == 'first' || _sky == 'evening';
        // the Friends tab is not there at all for anyone who answered the eating-disorder question (the web app's F.available)
        final fr = widget.store.friends.enabled;
        if (!fr && tab == 2) _go(0);
        final tabs = [
          (i: 0, icon: moonIcon ? LineIcon.moon : LineIcon.sun, label: l('Today', '今天')),
          (i: 1, icon: LineIcon.days, label: l('Days', '日子')),
          if (fr) (i: 2, icon: LineIcon.friends, label: l('Friends', '朋友')),
          (i: 3, icon: LineIcon.me, label: l('Me', '我的')),
        ];
        final pos = math.max(0, tabs.indexWhere((x) => x.i == tab));
        final mq = MediaQuery.of(context);
        return SkyScope(
          c: sky,
          child: ColoredBox(
            color: onToday ? sky.sky : pal.bg,
            child: Stack(children: [
              Positioned.fill(
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  child: IndexedStack(index: tab, children: [
                  TodayScreen(store: widget.store),
                  DaysScreen(store: widget.store, visible: tab == 1, onGoToday: () => setState(() => _go(0))),
                  FriendsScreen(store: widget.store, visible: tab == 2),
                  MeScreen(store: widget.store),
                  ]),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 12 + mq.padding.bottom,
                height: 64,
                // Hidden, it slides below the screen's edge (with its shadow) and fades; Reduce Motion only fades it.
                child: IgnorePointer(
                  ignoring: tabsOff,
                  child: AnimatedSlide(
                    key: const ValueKey('tabSlide'),
                    offset: Offset(0, tabsOff && !mq.disableAnimations ? (64 + 28 + 12 + mq.padding.bottom) / 64 : 0),
                    duration: mq.disableAnimations ? Duration.zero : const Duration(milliseconds: 500),
                    curve: const Cubic(.2, 1, .3, 1),
                    child: AnimatedOpacity(
                      key: const ValueKey('tabFade'),
                      opacity: tabsOff ? 0 : 1,
                      duration: Duration(milliseconds: tabsOff ? 250 : 300),
                      curve: Curves.ease,
                      child: Glass(
                  key: const ValueKey('tabBar'),
                  color: bar.glass,
                  blur: 24,
                  saturate: 1.8,
                  radius: BorderRadius.circular(999),
                  edge: bar.ink.withValues(alpha: .14),
                  shadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 24, offset: Offset(0, 8))],
                  child: LayoutBuilder(builder: (context, b) {
                    final w = (b.maxWidth - 12) / tabs.length;
                    return Stack(children: [
                      AnimatedPositioned(
                        duration: mq.disableAnimations ? Duration.zero : const Duration(milliseconds: 550),
                        curve: const _Spring(),
                        left: 6 + w * pos,
                        top: 6,
                        width: w,
                        height: 52,
                        child: AnimatedContainer(key: const ValueKey('tabPill'), duration: const Duration(milliseconds: 300), decoration: BoxDecoration(color: bar.fill, borderRadius: BorderRadius.circular(999))),
                      ),
                      // the tabs sit exactly on the pill's track: 6 in from every edge and 52 tall, so icon and label are centred in the pill
                      Positioned(
                        left: 6,
                        right: 6,
                        top: 6,
                        height: 52,
                        child: Row(children: [
                          for (final tb in tabs)
                            Expanded(
                              child: Semantics(
                                button: true,
                                selected: tab == tb.i,
                                label: tb.label,
                                excludeSemantics: true,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    if (tab == tb.i) return;
                                    Haptics.play('select');
                                    setState(() => _go(tb.i));
                                  },
                                  child: SizedBox(
                                    height: 52,
                                    child: Column(key: ValueKey('tab${tb.i}'), mainAxisAlignment: MainAxisAlignment.center, children: [
                                      LineIcon(tb.icon, size: 24, stroke: tab == tb.i ? 2.1 : 1.7, color: tab == tb.i ? bar.sel : bar.ink2),
                                      const SizedBox(height: 1),
                                      Text(tb.label, style: TextStyle(fontSize: zh ? 12 : 11, fontWeight: FontWeight.w500, height: 1.1, letterSpacing: .1, color: tab == tb.i ? bar.sel : bar.ink2)),
                                    ]),
                                  ),
                                ),
                              ),
                            ),
                        ]),
                      ),
                    ]);
                  }),
                      ),
                    ),
                  ),
                ),
              ),
              if (_setupUp) Positioned.fill(child: SetupScreen(key: const ValueKey('setup'), store: widget.store, onGone: () {
                setState(() => _setupUp = false);
                // set up from a friend's invite link: once the sun has landed on Today, Friends opens with the group to join
                if (_invite) {
                  Timer(const Duration(milliseconds: 900), () {
                    if (mounted && _invite && tab != 2) setState(() => _go(2));
                  });
                }
              })),
            ]),
          ),
        );
      },
    );
  }
}

/// The web app's springy tab pill: linear(0, .18 6%, .52 13%, .82 21%, 1.03 30%, 1.07 38%, 1.04 46%, 1.01 56%, .995 70%, 1).
class _Spring extends Curve {
  const _Spring();
  static const _p = [
    [0.0, 0.0], [.06, .18], [.13, .52], [.21, .82], [.30, 1.03], [.38, 1.07], [.46, 1.04], [.56, 1.01], [.70, .995], [1.0, 1.0],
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
