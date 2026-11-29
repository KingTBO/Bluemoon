import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// One tab of Apple's own tab bar: [id] is the app's tab number, [symbol] and [selectedSymbol] are SF Symbols.
typedef NativeTab = ({int id, String title, String symbol, String selectedSymbol});

/// Apple's own tab bar (UITabBar, ios/Runner/AppDelegate.swift NativeTabBar) on iOS 26 and later, where UIKit draws it in
/// Liquid Glass with Apple's interactive selection: press and drag along the bar and the selected tab lifts into a glass lens
/// that magnifies the icon and flows from tab to tab (Tengbo's choice, 2026-11-29, from a recording of Apple Music).
/// The bar tells how tall it is (it includes the home indicator's strip), and which tab was tapped. Scrolled down, [mini]
/// narrows it to a pill of icons around its centre, as the app's own bar shrinks on other phones (the team's ask, 2026-11-29).
class NativeTabBar extends StatefulWidget {
  final List<NativeTab> tabs;
  final int selected;
  final Color tint;
  final bool dark;
  final bool mini;
  final ValueChanged<int> onSelect;
  const NativeTabBar({super.key, required this.tabs, required this.selected, required this.tint, required this.dark, this.mini = false, required this.onSelect});

  @override
  State<NativeTabBar> createState() => _NativeTabBarState();
}

class _NativeTabBarState extends State<NativeTabBar> {
  MethodChannel? _ch;
  double? _h;

  Map<String, dynamic> get _args => {
        'tabs': [for (final t in widget.tabs) {'id': t.id, 'title': t.title, 'symbol': t.symbol, 'selectedSymbol': t.selectedSymbol}],
        'selected': widget.selected,
        'tint': widget.tint.toARGB32(),
        'dark': widget.dark,
        'mini': widget.mini,
      };

  void _created(int id) {
    _ch = MethodChannel('lightly/tabbar_$id')
      ..setMethodCallHandler((c) async {
        if (!mounted) return;
        if (c.method == 'select' && c.arguments is int) widget.onSelect(c.arguments as int);
        if (c.method == 'height' && c.arguments is num) {
          final h = (c.arguments as num).toDouble();
          if (h > 0 && h != _h) setState(() => _h = h);
        }
      });
  }

  @override
  void didUpdateWidget(NativeTabBar old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.tabs, widget.tabs) || old.selected != widget.selected || old.tint != widget.tint || old.dark != widget.dark || old.mini != widget.mini) {
      _ch?.invokeMethod('update', _args).catchError((_) {});
    }
  }

  @override
  void dispose() {
    _ch?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // until the bar reports its own height: Apple's 49-point bar above the home indicator's strip
    final h = _h ?? 49 + MediaQuery.of(context).padding.bottom;
    return SizedBox(
      key: const ValueKey('nativeTabBar'),
      height: h,
      child: UiKitView(
        viewType: 'lightly/tabbar',
        creationParams: _args,
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: _created,
        // every touch on the bar belongs to it, so a finger can press and slide the lens from tab to tab
        gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())},
      ),
    );
  }
}
