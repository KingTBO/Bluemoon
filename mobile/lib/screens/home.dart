import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../native/device.dart';
import '../ui/native_tab_bar.dart';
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
import '../ui/platform_look.dart';

/// The app's frame: the four tabs and the floating glass tab bar (the web app's .tabs).
/// On Today the bar takes the sky's colours; on the other tabs the system's.
class Home extends StatefulWidget {
  final Store store;
  const Home({super.key, required this.store});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  int tab = 0;
  Timer? _t;
  String _sky = 'night';
  bool _setupUp = false; // setup shows over the app until its sun has landed on Today

  // The tab bar keeps its full size while a page scrolls, on every phone. It used to shrink to a pill of icons on the way
  // down; Tengbo found that buggy and packed on the iPhone and had it taken out (2026-11-29).
  void _go(int i) {
    tab = i;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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

  // The iPhone's status bar (time, signal, battery). Tengbo found on 2026-11-29 that in dark mode, coming back to the app
  // turned it black until another tab was opened: iOS had reset it while the app was away, and Flutter only sends a style
  // when it changes, so the same style was never sent again. Coming back (or the phone switching light and dark), the
  // last style is forgotten with a placeholder iOS ignores, and the next frame sends the screen's real style again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _restyle();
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
            child: ColoredBox(
              color: onToday ? sky.sky : pal.bg,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: IndexedStack(
                      index: tab,
                      children: [
                        TodayScreen(store: widget.store),
                        DaysScreen(store: widget.store, visible: tab == 1, onGoToday: () => setState(() => _go(0))),
                        FriendsScreen(store: widget.store, visible: tab == 2),
                        MeScreen(store: widget.store),
                      ],
                    ),
                  ),
                  // iOS 26 and later: Apple's own tab bar in Liquid Glass, with Apple's lens under a finger (lib/ui/native_tab_bar.dart).
                  // It sits at the very foot of the screen and draws its own floating capsule above the home indicator.
                  if (Device.liquidGlass && !_setupUp)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: NativeTabBar(
                        tabs: [
                          for (final tb in tabs)
                            (
                              id: tb.i,
                              title: tb.label,
                              symbol: switch (tb.i) {
                                0 => moonIcon ? 'moon' : 'sun.max',
                                1 => 'calendar',
                                2 => 'person.2',
                                _ => 'person.crop.circle',
                              },
                              selectedSymbol: switch (tb.i) {
                                0 => moonIcon ? 'moon.fill' : 'sun.max.fill',
                                1 => 'calendar',
                                2 => 'person.2.fill',
                                _ => 'person.crop.circle.fill',
                              },
                            ),
                        ],
                        selected: tab,
                        tint: bar.sel,
                        dark: bar.ink.computeLuminance() > .5,
                        onSelect: (i) {
                          if (i == tab) return;
                          Haptics.play('select');
                          setState(() => _go(i));
                        },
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
                                                        child: Column(
                                                          key: ValueKey('tab${tb.i}'),
                                                          mainAxisAlignment: MainAxisAlignment.center,
                                                          children: [
                                                            LineIcon(tb.icon, size: 24, stroke: tab == tb.i ? 2.1 : 1.7, color: tab == tb.i ? bar.sel : bar.ink2),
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
                                                                color: tab == tb.i ? bar.sel : bar.ink2,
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
                  if (androidLook && !_setupUp)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        key: const ValueKey('tabBar'),
                        height: fixedTabBarH + mq.padding.bottom,
                        padding: EdgeInsets.only(bottom: mq.padding.bottom),
                        decoration: BoxDecoration(
                          color: Color.alphaBlend(bar.glass, onToday ? sky.sky2 : pal.bg),
                          border: Border(top: BorderSide(color: bar.ink.withValues(alpha: .12), width: .5)),
                        ),
                        child: Row(
                          children: [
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
                                    // icon over its name on every tab (Tengbo, 2 Dec 2026: testers wanted the names back); the
                                    // chosen icon sits in a pill that opens out from its centre, and its name takes the tint
                                    child: TweenAnimationBuilder<double>(
                                      tween: Tween(end: tab == tb.i ? 1 : 0),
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
                                                    key: tab == tb.i ? const ValueKey('tabPill') : null,
                                                    width: 24 + 32 * v,
                                                    decoration: BoxDecoration(
                                                      color: bar.sel.withValues(alpha: .12 * v),
                                                      borderRadius: BorderRadius.circular(999),
                                                    ),
                                                  ),
                                                ),
                                                LineIcon(tb.icon, size: 24, stroke: tab == tb.i ? 2.1 : 1.7, color: tab == tb.i ? bar.sel : bar.ink2),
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
                                              fontWeight: tab == tb.i ? FontWeight.w600 : FontWeight.w500,
                                              height: 1.1,
                                              letterSpacing: .1,
                                              color: tab == tb.i ? bar.sel : bar.ink2,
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
                      child: SetupScreen(
                        key: const ValueKey('setup'),
                        store: widget.store,
                        onGone: () {
                          setState(() => _setupUp = false);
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
  }
}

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
