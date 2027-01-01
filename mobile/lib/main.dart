import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry, PlatformDispatcher;
import 'package:flutter/services.dart';

import 'brand/brand.g.dart';
import 'native/device.dart';
import 'native/health.dart';
import 'native/live.dart';
import 'native/notify.dart';
import 'native/push.dart';
import 'native/sounds.dart';
import 'native/follow.dart';
import 'native/group_widget.dart';
import 'native/home_widgets.dart';
import 'native/takeout_shield.dart';
import 'native/wallpaper.dart';
import 'screens/home.dart';
import 'state/stats.dart';
import 'state/store.dart';
import 'ui/l10n.dart';
import 'ui/orb.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Instrument Sans's licence (SIL OFL 1.1) travels with the app
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Instrument Sans'], await rootBundle.loadString('assets/fonts/OFL.txt'));
    yield LicenseEntryWithLineBreaks(['Ma Shan Zheng'], await rootBundle.loadString('assets/fonts/OFL-MaShanZheng.txt'));
    yield LicenseEntryWithLineBreaks(['Noto Serif SC'], await rootBundle.loadString('assets/fonts/OFL-NotoSerifSC.txt'));
    yield LicenseEntryWithLineBreaks(['LXGW WenKai'], await rootBundle.loadString('assets/fonts/OFL-LXGWWenKai.txt'));
    // 轻伴's icons are Phosphor's (MIT; lib/ui/ph.dart)
    yield LicenseEntryWithLineBreaks(['Phosphor Icons'], await rootBundle.loadString('assets/licenses/phosphor.txt'));
    // the stars of the night sky, the figures' lines and the Milky Way (轻伴 and Bluemoon) come from d3-celestial (BSD 3-Clause;
    // lib/core/star_cat.g.dart, lib/core/sky_figures.g.dart)
    yield LicenseEntryWithLineBreaks(['d3-celestial star catalogue'], await rootBundle.loadString('assets/licenses/d3-celestial.txt'));
    // where China's cities and counties lie, to name the city a shared location is in (轻伴 and Bluemoon), is from GeoNames
    // (CC BY 4.0, which asks for this credit; lib/core/cn_cities.g.dart)
    yield LicenseEntryWithLineBreaks(['GeoNames'], await rootBundle.loadString('assets/licenses/geonames.txt'));
  });
  // draw under the status bar and the navigation bar, so the sky reaches the edges (no navy strip at the bottom)
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0x00000000),
      systemNavigationBarColor: Color(0x00000000),
      systemNavigationBarDividerColor: Color(0x00000000),
      systemNavigationBarContrastEnforced: false,
      systemStatusBarContrastEnforced: false,
    ),
  );
  await Device.loadZone();
  await Device.loadGlass();
  await Device.loadMemory();
  final store = Store();
  await store.load();
  // 轻伴 only: anonymous counts + crash reports to our own China server, after the sign-in agreement (state/stats.dart)
  await Stats.load(store.prefs!);
  final shown = FlutterError.onError;
  FlutterError.onError = (d) {
    shown?.call(d);
    if (!d.silent) Stats.crash(d.exception, d.stack);
  };
  PlatformDispatcher.instance.onError = (e, s) {
    Stats.crash(e, s);
    return false;
  };
  runApp(App(store: store));
  Stats.opened();
  // sign-in links (email, Google) come back through the app's own link; signed in, back up now and when the app comes back
  store.cloud.boot();
  AppLifecycleListener(onResume: () {
    store.cloud.resumed();
    Stats.opened();
  });
  // the running fast on the Dynamic Island and Lock Screen (iPhone) or as a Live Update (Android)
  LiveFast.attach(store);
  // Apple Health / Health Connect: weight from a scale, sleep and resting heart rate during fasts (only what Me turned on)
  HealthLink.i.attach(store);
  // Cheer notifications from friends (docs/push.md): nothing is asked here; Friends asks the first time a group shows
  Push.i.attach(store);
  // the Moon wallpaper (Android): hands it the fast and the sky; nothing is set until the person picks it in Me
  Wallpaper.i.attach(store);
  // the Home Screen and Lock Screen widgets (轻伴 first; docs/widgets.md): hands them the fast, the sky and the 节气
  HomeWidgets.attach(store);
  GroupWidget.attach(store);
  // the test page's switch "Follow 轻伴's fast" (Bluemoon on an iPhone that has both apps)
  FollowCn.attach(store);
  // 轻伴's 断食时挡外卖 (iPhone): reads its state for Me and keeps her 15 minutes a week; the shield itself follows the
  // widgets' snapshot
  TakeoutShield.i.attach(store);
  // the app's sounds (docs/sounds.md), and their notification versions where the system looks for them, before any is planned
  await Sounds.init();
  Notify.i.attach(store);
}

class App extends StatelessWidget {
  final Store store;
  const App({super.key, required this.store});

  /// Apple's look, drawn in the app's typeface (ui/theme.dart kFont): every Cupertino text style keeps its size and
  /// colour and only changes the font.
  static final theme = () {
    final t = const CupertinoTextThemeData(primaryColor: DarkColors.tint);
    TextStyle f(TextStyle s) => s.copyWith(fontFamily: kFont);
    return CupertinoThemeData(
      primaryColor: DarkColors.tint,
      textTheme: t.copyWith(
        textStyle: f(t.textStyle),
        actionTextStyle: f(t.actionTextStyle),
        actionSmallTextStyle: f(t.actionSmallTextStyle),
        tabLabelTextStyle: f(t.tabLabelTextStyle),
        navTitleTextStyle: f(t.navTitleTextStyle),
        navLargeTitleTextStyle: f(t.navLargeTitleTextStyle),
        navActionTextStyle: f(t.navActionTextStyle),
        pickerTextStyle: f(t.pickerTextStyle),
        dateTimePickerTextStyle: f(t.dateTimePickerTextStyle),
      ),
    );
  }();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final phoneZh = WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'zh';
        final zh = store.lang == null ? phoneZh : store.lang == 'zh';
        Orb.flat = !store.d3;
        return Lang(
          zh: zh,
          child: CupertinoApp(
            title: zh ? Brand.nameZh : Brand.nameEn,
            debugShowCheckedModeBanner: false,
            theme: theme,
            // Me, Appearance: Light or Dark sets the brightness every screen reads; Auto keeps the phone's. The app is always
            // wrapped in the same MediaQuery: returning the bare child for Auto changed the tree's shape, so a switch to or
            // from Auto rebuilt every screen from scratch (the moon reloaded and showed blurry first, Tengbo 27 Nov 2026).
            builder: (c, child) {
              final mq = MediaQuery.of(c);
              final b = store.theme == 'auto' ? mq.platformBrightness : (store.theme == 'dark' ? Brightness.dark : Brightness.light);
              return MediaQuery(data: mq.copyWith(platformBrightness: b), child: child!);
            },
            home: Home(store: store),
          ),
        );
      },
    );
  }
}
