import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import 'brand/brand.g.dart';
import 'native/device.dart';
import 'native/health.dart';
import 'native/live.dart';
import 'native/notify.dart';
import 'native/push.dart';
import 'screens/home.dart';
import 'state/store.dart';
import 'ui/l10n.dart';
import 'ui/orb.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
  final store = Store();
  await store.load();
  runApp(App(store: store));
  // sign-in links (email, Google) come back through the app's own link; signed in, back up now and when the app comes back
  store.cloud.boot();
  AppLifecycleListener(onResume: store.cloud.resumed);
  // the running fast on the Dynamic Island and Lock Screen (iPhone) or as a Live Update (Android)
  LiveFast.attach(store);
  // Apple Health / Health Connect: weight from a scale, sleep and resting heart rate during fasts (only what Me turned on)
  HealthLink.i.attach(store);
  // Cheer notifications from friends (docs/push.md): nothing is asked here; Friends asks the first time a group shows
  Push.i.attach(store);
  Notify.i.attach(store);
}

class App extends StatelessWidget {
  final Store store;
  const App({super.key, required this.store});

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
            theme: const CupertinoThemeData(primaryColor: DarkColors.tint),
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
