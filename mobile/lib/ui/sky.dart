import 'package:flutter/widgets.dart';

/// The colours of Today under each sky, from the web app's css/app.css ([data-sky] blocks).
/// sky = top of the screen, sky2 = the bottom; ink = text; unlit and rim = the disc and the track; glass = pills, cards, the tab bar.
class SkyTheme {
  final Color sky, sky2, ink, ink2, unlit, rim, glass, tabSel, tabFill;
  final double stars;
  final bool dark; // light text (night, first light, evening)
  const SkyTheme({
    required this.sky,
    required this.sky2,
    required this.ink,
    required this.ink2,
    required this.unlit,
    required this.rim,
    required this.glass,
    required this.tabSel,
    required this.tabFill,
    this.stars = 0,
    required this.dark,
  });

  static const _w = Color(0xFFFFFFFF), _wi2 = Color(0xCCEBEBF5), _k = Color(0xFF1C1C1E);
  static const night = SkyTheme(sky: Color(0xFF0E1430), sky2: Color(0xFF1A2250), stars: 1, ink: _w, ink2: _wi2, unlit: Color(0x1AFFFFFF), rim: Color(0x47FFFFFF), glass: Color(0x8C282C46), tabSel: _w, tabFill: Color(0x29FFFFFF), dark: true);
  static const first = SkyTheme(sky: Color(0xFF33406E), sky2: Color(0xFF5A5A92), stars: .45, ink: _w, ink2: _wi2, unlit: Color(0x1FFFFFFF), rim: Color(0x4DFFFFFF), glass: Color(0x803C446E), tabSel: _w, tabFill: Color(0x29FFFFFF), dark: true);
  static const dawn = SkyTheme(sky: Color(0xFF8FB4DE), sky2: Color(0xFFF0B48C), ink: _k, ink2: Color(0xBD1C1C1E), unlit: Color(0x1A1C1C1E), rim: Color(0x421C1C1E), glass: Color(0x73FFFFFF), tabSel: _k, tabFill: Color(0x8CFFFFFF), dark: false);
  static const morning = SkyTheme(sky: Color(0xFF8FC3EA), sky2: Color(0xFFCDE6F6), ink: _k, ink2: Color(0xC21C1C1E), unlit: Color(0x171C1C1E), rim: Color(0x3D1C1C1E), glass: Color(0x80FFFFFF), tabSel: _k, tabFill: Color(0x8CFFFFFF), dark: false);
  static const day = SkyTheme(sky: Color(0xFFA9D6F2), sky2: Color(0xFFE1F0FA), ink: _k, ink2: Color(0xC21C1C1E), unlit: Color(0x141C1C1E), rim: Color(0x381C1C1E), glass: Color(0x8CFFFFFF), tabSel: _k, tabFill: Color(0x8CFFFFFF), dark: false);
  static const sunset = SkyTheme(sky: Color(0xFF9DB4D8), sky2: Color(0xFFF3B07C), ink: _k, ink2: Color(0xBD1C1C1E), unlit: Color(0x1A1C1C1E), rim: Color(0x421C1C1E), glass: Color(0x73FFFFFF), tabSel: _k, tabFill: Color(0x8CFFFFFF), dark: false);
  static const evening = SkyTheme(sky: Color(0xFF2C3762), sky2: Color(0xFF6C5A88), stars: .7, ink: _w, ink2: _wi2, unlit: Color(0x1CFFFFFF), rim: Color(0x4DFFFFFF), glass: Color(0x80384068), tabSel: _w, tabFill: Color(0x29FFFFFF), dark: true);

  static SkyTheme of(String id) => switch (id) {
        'first' => first,
        'dawn' => dawn,
        'morning' => morning,
        'day' => day,
        'sunset' => sunset,
        'evening' => evening,
        _ => night,
      };

  /// Skies cross-fade (the web app eases them over 1.2 s).
  static SkyTheme lerp(SkyTheme a, SkyTheme b, double t) => SkyTheme(
        sky: Color.lerp(a.sky, b.sky, t)!,
        sky2: Color.lerp(a.sky2, b.sky2, t)!,
        ink: Color.lerp(a.ink, b.ink, t)!,
        ink2: Color.lerp(a.ink2, b.ink2, t)!,
        unlit: Color.lerp(a.unlit, b.unlit, t)!,
        rim: Color.lerp(a.rim, b.rim, t)!,
        glass: Color.lerp(a.glass, b.glass, t)!,
        tabSel: Color.lerp(a.tabSel, b.tabSel, t)!,
        tabFill: Color.lerp(a.tabFill, b.tabFill, t)!,
        stars: a.stars + (b.stars - a.stars) * t,
        dark: t < .5 ? a.dark : b.dark,
      );
}

class SkyTween extends Tween<SkyTheme> {
  SkyTween({super.begin, super.end});
  @override
  SkyTheme lerp(double t) => SkyTheme.lerp(begin!, end!, t);
}

/// The sky colours for everything below it on Today.
class SkyScope extends InheritedWidget {
  final SkyTheme c;
  const SkyScope({super.key, required this.c, required super.child});
  static SkyTheme of(BuildContext ctx) => ctx.dependOnInheritedWidgetOfExactType<SkyScope>()?.c ?? SkyTheme.night;
  @override
  bool updateShouldNotify(SkyScope old) => old.c != c;
}
