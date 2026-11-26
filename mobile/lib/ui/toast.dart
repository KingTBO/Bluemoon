import 'dart:async';

import 'package:flutter/widgets.dart';

/// A short message at the top of the screen (the web app's toast): dark glass, white text, gone after 3.4 seconds.
class Toast {
  static OverlayEntry? _e;
  static Timer? _t;

  static void show(BuildContext context, String msg) {
    final o = Overlay.maybeOf(context, rootOverlay: true);
    if (o == null) return;
    _t?.cancel();
    _e?.remove();
    final top = MediaQuery.of(context).padding.top;
    final e = OverlayEntry(
      builder: (c) => Positioned(
        left: 16,
        right: 16,
        top: (top > 14 ? top : 14) + 6,
        child: IgnorePointer(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 450),
            curve: const Cubic(.16, 1, .3, 1),
            builder: (c, v, child) => Opacity(opacity: v.clamp(0, 1), child: Transform.translate(offset: Offset(0, -12 * (1 - v)), child: child)),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(color: const Color(0xEB28282C), borderRadius: BorderRadius.circular(16)),
              child: Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 15, fontWeight: FontWeight.w500, height: 1.35, decoration: TextDecoration.none)),
            ),
          ),
        ),
      ),
    );
    _e = e;
    o.insert(e);
    _t = Timer(const Duration(milliseconds: 3400), () {
      if (_e == e) {
        e.remove();
        _e = null;
      }
    });
  }
}
