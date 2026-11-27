import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';

import '../native/haptics.dart';
import '../state/store.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/sky.dart';
import '../ui/theme.dart';
import '../ui/toast.dart';
import '../ui/today_parts.dart';
import 'days.dart';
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
    _t = Timer.periodic(const Duration(seconds: 10), (_) => _check());
    widget.store.cloud.say.addListener(_said);
    widget.store.goTab = (i) {
      if (mounted) setState(() => _go(i));
    };
  }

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
        final tabs = [
          (icon: moonIcon ? LineIcon.moon : LineIcon.sun, label: l('Today', '今天')),
          (icon: LineIcon.days, label: l('Days', '日子')),
          (icon: LineIcon.friends, label: l('Friends', '朋友')),
          (icon: LineIcon.me, label: l('Me', '我的')),
        ];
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
                  _Later(title: l('Friends', '朋友'), text: l('Friends comes after Days, Me and Ramadan mode.', '“朋友”会在日子、我的和斋月模式之后加入。')),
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
                        left: 6 + w * tab,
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
                          for (var i = 0; i < tabs.length; i++)
                            Expanded(
                              child: Semantics(
                                button: true,
                                selected: tab == i,
                                label: tabs[i].label,
                                excludeSemantics: true,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    if (tab == i) return;
                                    Haptics.play('select');
                                    setState(() => _go(i));
                                  },
                                  child: SizedBox(
                                    height: 52,
                                    child: Column(key: ValueKey('tab$i'), mainAxisAlignment: MainAxisAlignment.center, children: [
                                      LineIcon(tabs[i].icon, size: 24, stroke: tab == i ? 2.1 : 1.7, color: tab == i ? bar.sel : bar.ink2),
                                      const SizedBox(height: 1),
                                      Text(tabs[i].label, style: TextStyle(fontSize: zh ? 12 : 11, fontWeight: FontWeight.w500, height: 1.1, letterSpacing: .1, color: tab == i ? bar.sel : bar.ink2)),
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
              if (_setupUp) Positioned.fill(child: SetupScreen(key: const ValueKey('setup'), store: widget.store, onGone: () => setState(() => _setupUp = false))),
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

/// A tab that is not built yet.
class _Later extends StatelessWidget {
  final String title, text;
  const _Later({required this.title, required this.text});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), mq = MediaQuery.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: pal.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: ColoredBox(
        color: pal.bg,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, math.max(mq.padding.top, 14) + 4, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -.7, color: pal.label)),
            const SizedBox(height: 12),
            Text(text, style: TextStyle(fontSize: 17, height: 1.4, color: pal.label2)),
          ]),
        ),
      ),
    );
  }
}
