import 'package:flutter/widgets.dart';

/// Every word ships in English and Simplified Chinese, like the web app's L(en, zh).
/// The app's own language setting wins over the phone's.
class Lang extends InheritedWidget {
  final bool zh;
  const Lang({super.key, required this.zh, required super.child});
  static bool of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<Lang>()?.zh ?? false;
  @override
  bool updateShouldNotify(Lang old) => old.zh != zh;
}

String L(BuildContext c, String en, String zh) => Lang.of(c) ? zh : en;
