import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'oklch.dart';

/// The colours of Today under each sky. Since 0.291.0 Today's own sky is [SkyTheme.real], worked out from the sun's height;
/// the seven named ones below (the web app's css/app.css, [data-sky] blocks) are what the paper season, setup's words and
/// the close-up's fixed inks still go by.
/// sky = top of the screen, sky2 = the bottom, band = all of it from top to bottom; ink = text; unlit and rim = the disc and the track; glass = pills, cards, the tab bar.
class SkyTheme {
  final Color sky, sky2, ink, ink2, unlit, rim, glass, tabSel, tabFill;
  final double stars;
  final bool dark; // light text (night, first light, evening)

  /// The sky from top to bottom, one colour for each of [bandStops]; null = the plain two-colour sky.
  final List<Color>? band;

  /// 轻伴's 「节后轻断季」 (0.211.0, Tengbo picked "甲 水墨宣纸" from pictures, 2026-12-11): Today is a sheet of paper, cream
  /// by day and 黛 ink at night, with a 朱砂 red sun and a gold moon (0.302.0; an ink-wash moon and a gold 金乌 sun before),
  /// Song digits and a small seal with the 农历 date.
  /// Parts of Today that have a paper form ask for it here.
  final bool paper;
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
    this.paper = false,
    this.band,
  });

  /// Where the colours of [bands] sit, top to bottom. Close together, because the phone mixes between two neighbours in
  /// plain RGB; .14 is where the two-colour skies begin to change and .55 the middle colour of the real one.
  static const bandStops = [0.0, .07, .14, .22, .3, .38, .465, .55, .625, .7, .775, .85, .925, 1.0];

  List<Color> get bands => band ?? [for (final p in bandStops) Color.lerp(sky, sky2, ((p - .14) / .86).clamp(0.0, 1.0))!];

  /// The sky's colour behind Today's curve (about 70% down), for the gaps cut round its dots.
  Color get behindTrack => band == null ? sky : band![9];

  /// The words on a solid button in the sky's ink (Today's Start fast, 0.293.0): dark on the white ink of a dark sky, white on
  /// the dark ink of a light one, and whichever reads while one sky fades into the other.
  Color get onInk => ink.computeLuminance() > .4 ? _k : _w;

  LinearGradient get gradient => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: bands, stops: bandStops);

  static const _w = Color(0xFFFFFFFF), _wi2 = Color(0xCCEBEBF5), _k = Color(0xFF1C1C1E);
  static const night = SkyTheme(sky: Color(0xFF0E1430), sky2: Color(0xFF1A2250), stars: 1, ink: _w, ink2: _wi2, unlit: Color(0x1AFFFFFF), rim: Color(0x47FFFFFF), glass: Color(0x8C282C46), tabSel: _w, tabFill: Color(0x29FFFFFF), dark: true);
  static const first = SkyTheme(sky: Color(0xFF33406E), sky2: Color(0xFF5A5A92), stars: .45, ink: _w, ink2: _wi2, unlit: Color(0x1FFFFFFF), rim: Color(0x4DFFFFFF), glass: Color(0x803C446E), tabSel: _w, tabFill: Color(0x29FFFFFF), dark: true);
  static const dawn = SkyTheme(sky: Color(0xFF8FB4DE), sky2: Color(0xFFF0B48C), ink: _k, ink2: Color(0xBD1C1C1E), unlit: Color(0x1A1C1C1E), rim: Color(0x421C1C1E), glass: Color(0x73FFFFFF), tabSel: _k, tabFill: Color(0x8CFFFFFF), dark: false);
  static const morning = SkyTheme(sky: Color(0xFF8FC3EA), sky2: Color(0xFFCDE6F6), ink: _k, ink2: Color(0xC21C1C1E), unlit: Color(0x171C1C1E), rim: Color(0x3D1C1C1E), glass: Color(0x80FFFFFF), tabSel: _k, tabFill: Color(0x8CFFFFFF), dark: false);
  static const day = SkyTheme(sky: Color(0xFFA9D6F2), sky2: Color(0xFFE1F0FA), ink: _k, ink2: Color(0xC21C1C1E), unlit: Color(0x141C1C1E), rim: Color(0x381C1C1E), glass: Color(0x8CFFFFFF), tabSel: _k, tabFill: Color(0x8CFFFFFF), dark: false);
  static const sunset = SkyTheme(sky: Color(0xFF9DB4D8), sky2: Color(0xFFF3B07C), ink: _k, ink2: Color(0xBD1C1C1E), unlit: Color(0x1A1C1C1E), rim: Color(0x421C1C1E), glass: Color(0x73FFFFFF), tabSel: _k, tabFill: Color(0x8CFFFFFF), dark: false);
  static const evening = SkyTheme(sky: Color(0xFF2C3762), sky2: Color(0xFF6C5A88), stars: .7, ink: _w, ink2: _wi2, unlit: Color(0x1CFFFFFF), rim: Color(0x4DFFFFFF), glass: Color(0x80384068), tabSel: _w, tabFill: Color(0x29FFFFFF), dark: true);

  // the season's paper: ink on cream by day, cream on 黛 at night (friends_spring's night and setup_spring's paper)
  static const _pi = Color(0xFF2A221C), _pi2 = Color(0xFF6B5E52), _ni = Color(0xFFF3EADB), _ni2 = Color(0xFFCFC3B3);
  static const paperDay = SkyTheme(sky: Color(0xFFF9F4EA), sky2: Color(0xFFECDFC8), ink: _pi, ink2: _pi2, unlit: Color(0x142A221C), rim: Color(0x3D2A221C), glass: Color(0x8CFFFFFF), tabSel: _pi, tabFill: Color(0x142A221C), dark: false, paper: true);
  static const paperNight = SkyTheme(sky: Color(0xFF17171F), sky2: Color(0xFF241C22), stars: .5, ink: _ni, ink2: _ni2, unlit: Color(0x1AF3EADB), rim: Color(0x40F3EADB), glass: Color(0x14FFFFFF), tabSel: _ni, tabFill: Color(0x1AFFFFFF), dark: true, paper: true);

  /// The season's paper for the sky [id]: the three dark skies are the ink night, the rest the cream day.
  static SkyTheme spring(String id) => switch (id) {
        'night' || 'first' || 'evening' => paperNight,
        _ => paperDay,
      };

  static SkyTheme of(String id) => switch (id) {
        'first' => first,
        'dawn' => dawn,
        'morning' => morning,
        'day' => day,
        'sunset' => sunset,
        'evening' => evening,
        _ => night,
      };

  // ---- the real sky (0.291.0) ----

  /// The skies: top, middle (55% down) and horizon, by day on a light phone and dimmed on one in dark mode. Since 0.333.0
  /// they are the five sky styles of the team's Figma file (Tengbo, 2026-12-28, first "C", their day and dusk with our
  /// blue evening, a minute later: "actually do everything with Figma set up"): its "Day" is midday, the light "Dawn"
  /// golden, "sunriswe" sunrise, the dark "Dawn" dusk and dawn, and "Night" the whole night, which from 0.291.0 was
  /// midnight's alone over a blue one of the app's own. Figma has no dimmed day, so those three are still the app's.
  static final _stops = {
    for (final e in const {
      'night': [0xFF181C1D, 0xFF181C1D, 0xFF1E2125],
      'dawn': [0xFF181C1D, 0xFF4F4064, 0xFF986254],
      'sunrise': [0xFF9DB4D8, 0xFFCCB2A5, 0xFFF3B07C],
      'midday': [0xFF5084B0, 0xFF92ABC4, 0xFF9BB1C7],
      'golden': [0xFF5084B0, 0xFF95AEC5, 0xFFECB084],
      'dusk': [0xFF181C1D, 0xFF4F4064, 0xFF986254],
      'sunrise dim': [0xFF27345F, 0xFF4F5180, 0xFFA8706A],
      'midday dim': [0xFF17325A, 0xFF24507E, 0xFF3E6E9C],
      'golden dim': [0xFF28335E, 0xFF5E4C6E, 0xFFA8643F],
    }.entries)
      e.key: [for (final v in e.value) Oklch.of(Color(v))],
  };

  /// Which sky stands at which height of the sun (degrees), on the way up and on the way down.
  static const _up = [(-12.0, 'night'), (-6.0, 'dawn'), (.5, 'sunrise'), (25.0, 'midday')];
  static const _down = [(-12.0, 'night'), (-5.0, 'dusk'), (3.0, 'golden'), (25.0, 'midday')];

  /// Between a dark sky and a light one lies a grey-bright stretch on which neither white nor dark words read well. On a
  /// light phone the sky goes through it in a few minutes instead of half an hour: [lo] to [hi] is that stretch (as a
  /// share of the way from one sky to the next), passed inside [w] either side of [m], which is the same height of the sun
  /// (about 3 degrees under the horizon) in the morning and in the evening.
  static double _swift(double t, double lo, double hi, double m, double w) {
    final a = m - w, b = m + w;
    if (t <= a) return t / a * lo;
    if (t >= b) return hi + (t - b) / (1 - b) * (1 - hi);
    return lo + (t - a) / (b - a) * (hi - lo);
  }

  static List<Oklch> _mix(List<Oklch> a, List<Oklch> b, double t) => [for (var i = 0; i < 3; i++) Oklch.lerp(a[i], b[i], t)];

  static List<Oklch> _at(List<(double, String)> way, double alt, bool dim) {
    List<Oklch> of(String k) => (dim ? _stops['$k dim'] : null) ?? _stops[k]!;
    if (alt <= way.first.$1) return of(way.first.$2);
    for (var i = 1; i < way.length; i++) {
      final (lo, a) = way[i - 1];
      final (hi, b) = way[i];
      if (alt > hi) continue;
      var t = (alt - lo) / (hi - lo);
      if (!dim && a == 'dawn') t = _swift(t, .22, .67, .445, .05);
      if (!dim && a == 'dusk') t = _swift(t, .25, .75, .24, .04);
      return _mix(of(a), of(b), t);
    }
    return of(way.last.$2);
  }

  static double _ease(double x) {
    x = x.clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  static double _contrast(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return (math.max(x, y) + .05) / (math.min(x, y) + .05);
  }

  /// The worst contrast of [ink] over the part of the sky from [bandStops] number [from] to [to].
  static double _reads(Color ink, List<Color> bands, [int from = 6, int to = 10]) {
    var w = 99.0;
    for (var i = from; i <= to; i++) {
      w = math.min(w, _contrast(Color.alphaBlend(ink, bands[i]), bands[i]));
    }
    return w;
  }

  /// The quiet words of this sky: as quiet as they can be and still read (4.5 to 1). Today's bare words stand between the
  /// middle of the screen and four fifths down; a page with words down to the horizon passes [to] 13.
  static Color quiet(List<Color> bands, {required bool dark, int to = 10}) {
    var c = dark ? _wi2 : const Color(0xC21C1C1E);
    for (var i = 0; i < 10 && _reads(c, bands, 6, to) < 4.5; i++) {
      c = Color.lerp(c, dark ? _w : _k, 1 / (10 - i))!;
    }
    return c;
  }

  /// Today's sky with the sun [alt] degrees up at the hour angle [hour] (core/sun.dart sunHeight): six skies of three
  /// colours, mixed in OKLCH by how high the sun is (0.291.0; Tengbo, 2026-12-22, picked "Yes, plus the dimmed dark-mode
  /// sky"). Round noon and midnight the morning's sky turns into the evening's over about three hours, so a day whose
  /// sun stays low (Oslo in December) has no jump in it. [dim]: the phone is in dark mode, the day skies are deeper and
  /// the words stay white.
  factory SkyTheme.real(double alt, double hour, {bool dim = false}) {
    final sky3 = _mix(_at(_up, alt, dim), _at(_down, alt, dim), _ease(.5 + .5 * math.sin(hour * math.pi / 180) / math.sin(22.5 * math.pi / 180)));
    final bands = [for (final p in bandStops) (p <= .55 ? Oklch.lerp(sky3[0], sky3[1], p / .55) : Oklch.lerp(sky3[1], sky3[2], (p - .55) / .45)).color];
    final dark = _reads(_w, bands) >= _reads(_k, bands);
    final full = dark ? _w : _k;
    final mid = sky3[1];
    return SkyTheme(
      sky: bands.first,
      sky2: bands.last,
      band: bands,
      stars: _ease((-alt - 3) / 9),
      ink: full,
      ink2: quiet(bands, dark: dark),
      unlit: dark ? const Color(0x1CFFFFFF) : const Color(0x171C1C1E),
      rim: dark ? const Color(0x4DFFFFFF) : const Color(0x3D1C1C1E),
      // a pane a little lighter and greyer than a dark sky, plain white on a light one
      glass: dark ? Oklch(.3 + .42 * (mid.l - .23), mid.c * .7, mid.h).color.withValues(alpha: .52) : const Color(0x80FFFFFF),
      tabSel: full,
      tabFill: dark ? const Color(0x29FFFFFF) : const Color(0x8CFFFFFF),
      dark: dark,
    );
  }

  /// How far two skies are apart: the largest step of any colour in them (0..255), or 255 when the words change ink.
  static double gap(SkyTheme a, SkyTheme b) {
    if (a.dark != b.dark || a.paper != b.paper) return 255;
    var g = 0.0;
    final x = a.bands, y = b.bands;
    for (var i = 0; i < x.length; i++) {
      g = [g, (x[i].r - y[i].r).abs(), (x[i].g - y[i].g).abs(), (x[i].b - y[i].b).abs()].reduce(math.max);
    }
    return g * 255;
  }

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
        paper: t < .5 ? a.paper : b.paper,
        band: _lerpBands(a, b, t),
      );

  static List<Color>? _lerpBands(SkyTheme a, SkyTheme b, double t) {
    if (t <= 0) return a.band;
    if (t >= 1) return b.band;
    if (a.band == null && b.band == null) return null;
    final x = a.bands, y = b.bands;
    return [for (var i = 0; i < x.length; i++) a.paper || b.paper ? Color.lerp(x[i], y[i], t)! : Oklch.lerp(Oklch.of(x[i]), Oklch.of(y[i]), t).color];
  }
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
