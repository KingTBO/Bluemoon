import 'dart:async';

import 'package:flutter/widgets.dart';

/// A short message at the top of the screen (the web app's toast): dark glass, white text, gone after 3.4 seconds.
class Toast {
  static const _ts = TextStyle(color: Color(0xFFFFFFFF), fontSize: 15, fontWeight: FontWeight.w500, height: 1.35, decoration: TextDecoration.none);
  static OverlayEntry? _e;
  static Timer? _t;

  /// With [onUndo], an Undo button sits at its end and it stays 5.6 seconds (the web app's has-undo toast). [stay] shortens
  /// that, for a toast that came late and must still leave on time (Cheer's Undo has to end before the friend's notification).
  static void show(BuildContext context, String msg, {VoidCallback? onUndo, String undo = 'Undo', int? stay}) {
    // from a sheet that has just closed, the context can be the navigator itself, which sits above its overlay
    final nav = context is StatefulElement && context.state is NavigatorState ? context.state as NavigatorState : null;
    final o = Overlay.maybeOf(context, rootOverlay: true) ?? nav?.overlay;
    if (o == null) return;
    _t?.cancel();
    _e?.remove();
    final top = MediaQuery.of(context).padding.top;
    late final OverlayEntry e;
    e = OverlayEntry(
      builder: (c) => Positioned(
        left: 16,
        right: 16,
        top: (top > 14 ? top : 14) + 6,
        child: IgnorePointer(
          ignoring: onUndo == null,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 450),
            curve: const Cubic(.16, 1, .3, 1),
            builder: (c, v, child) => Opacity(opacity: v.clamp(0, 1), child: Transform.translate(offset: Offset(0, -12 * (1 - v)), child: child)),
            child: Container(
              // with Undo, the button runs the toast's full height (44) and up to its right edge, so it is easy to hit
              padding: onUndo == null ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12) : const EdgeInsets.fromLTRB(16, 0, 8, 0),
              decoration: BoxDecoration(color: const Color(0xEB28282C), borderRadius: BorderRadius.circular(16)),
              child: onUndo == null
                  ? Text(msg, textAlign: TextAlign.center, style: _ts)
                  : Row(children: [
                      Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(msg, style: _ts))),
                      const SizedBox(width: 12),
                      GestureDetector(
                        key: const ValueKey('toastUndo'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (_e != e) return;
                          _t?.cancel();
                          e.remove();
                          _e = null;
                          onUndo();
                        },
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          alignment: Alignment.center,
                          child: Text(undo, style: const TextStyle(color: Color(0xFFFFD60A), fontSize: 15, fontWeight: FontWeight.w600, decoration: TextDecoration.none)),
                        ),
                      ),
                    ]),
            ),
          ),
        ),
      ),
    );
    _e = e;
    o.insert(e);
    _t = Timer(Duration(milliseconds: stay ?? (onUndo == null ? 3400 : 5600)), () {
      if (_e == e) {
        e.remove();
        _e = null;
      }
    });
  }
}
