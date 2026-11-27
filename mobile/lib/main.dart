import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import 'brand/brand.g.dart';
import 'native/device.dart';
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
  final store = Store();
  await store.load();
  runApp(App(store: store));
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
            // Me, Appearance: Light or Dark sets the brightness every screen reads; Auto keeps the phone's
            builder: (c, child) => store.theme == 'auto'
                ? child!
                : MediaQuery(data: MediaQuery.of(c).copyWith(platformBrightness: store.theme == 'dark' ? Brightness.dark : Brightness.light), child: child!),
            home: Home(store: store),
          ),
        );
      },
    );
  }
}
