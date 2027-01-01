// 轻伴's 节气 paintings (0.344.0; Tengbo, 2027-01-01, of Friends: "they usually will have a hero image I think needs to be
// very well developed", picked "乙 节气画", "我觉得节气的设计非常好看 但是我们要有24个画风", and for the disc "乙 真实的,颜色调进画里").
//
// One painting for each of the 24 solar terms: Today's sky of that minute, one disc (the real Moon at night, the real Sun
// by day, toned to the painting), one thing of the season across it, and a low band of land. A painting is drawn once, in
// midday's colours, and toned for the night, dusk and sunrise, so it follows the day as Today and Days do ("现在今天的
// 日子的背景全部围绕 当天的时间段而变化 我觉得 搭子也需要这样 才能保证完全的统一").
//
// The sky, the light round the disc and the disc are drawn here. The land and the season's thing are pictures, one for
// each term and time of day (assets/terms/<term>-<time>.webp, written by tool/term_art): their painted edges are made by a
// filter the phone does not have. No people and no food in any of them.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'sky.dart';

/// The four times of day a painting is toned for, in the order of [TermArt.tones].
const termTimes = ['night', 'dusk', 'sunrise', 'day'];

/// The pictures of the paintings, read once and kept: the four of the term on show, the discs and the two textures.
class TermPics {
  static final _got = <String, ui.Image>{};
  static final _wait = <String, Future<ui.Image?>>{};

  /// Tests count what was asked for without reading a picture.
  static bool read = true;

  static ui.Image? of(String name) => _got[name];

  static Future<ui.Image?> load(String name) => _wait[name] ??= _read(name);

  static Future<ui.Image?> _read(String name) async {
    if (!read) return null;
    try {
      final d = await rootBundle.load('assets/terms/$name');
      final codec = await ui.instantiateImageCodec(d.buffer.asUint8List());
      final img = (await codec.getNextFrame()).image;
      _got[name] = img;
      return img;
    } catch (_) {
      _wait.remove(name); // asked again the next time the painting is built
      return null;
    }
  }

  /// Another term's four pictures make room (each is three megabytes once it is opened).
  static void keep(String term) {
    for (final k in _got.keys.toList()) {
      if (k.endsWith('.webp') && !k.startsWith('$term-')) {
        _got.remove(k)?.dispose();
        _wait.remove(k);
      }
    }
  }
}

/// A 节气 painting, as wide as it is given and 490 to 393 of that high; what does not fit below is cut off.
class TermArt extends StatefulWidget {
  /// The term's key, "xiaohan" (core/solar_terms.dart).
  final String term;

  /// Today's sky of this minute.
  final SkyTheme sky;

  /// How much of the night's, dusk's, sunrise's and midday's painting shows ([termTones]); they add up to 1.
  final List<double> tones;
  const TermArt({super.key, required this.term, required this.sky, required this.tones});

  /// The painting's own frame: everything in it is placed on 393 by 490 points.
  static const w = 393.0, h = 490.0;

  /// The disc's middle and radius in that frame.
  static const disc = Offset(238, 226), r = 104.0;

  @override
  State<TermArt> createState() => _TermArtState();
}

class _TermArtState extends State<TermArt> {
  static const _always = ['moon.jpg', 'sun-day.jpg', 'sun-sunrise.jpg', 'sun-dusk.jpg', 'mottle.jpg', 'grain.png'];

  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(TermArt old) {
    super.didUpdateWidget(old);
    _ask();
  }

  void _ask() {
    final w = widget;
    TermPics.keep(w.term);
    for (final n in [..._always, for (var i = 0; i < 4; i++) if (w.tones[i] > 0) '${w.term}-${termTimes[i]}.webp']) {
      if (TermPics.of(n) != null) continue;
      TermPics.load(n).then((img) {
        if (img != null && mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return RepaintBoundary(
      child: ClipRect(
        child: CustomPaint(
          key: const ValueKey('termArt'),
          painter: _ArtPainter(w.term, w.sky, w.tones, [for (final n in _always) TermPics.of(n)], [for (final t in termTimes) TermPics.of('${w.term}-$t.webp')]),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// How much of each painting shows with the sun [alt] degrees up at the hour angle [hour]: the same way through the day as
/// [SkyTheme.real] goes through its skies, so the land and the flowers turn with the sky behind them. The late afternoon's
/// golden sky has no painting of its own and stands between midday's and sunrise's. [dim]: the phone is in dark mode, its
/// day skies are deep and the painting under them is half in dusk's colours.
List<double> termTones(double alt, double hour, {bool dim = false}) {
  const n = [1.0, 0.0, 0.0, 0.0], d = [0.0, 1.0, 0.0, 0.0], r = [0.0, 0.0, 1.0, 0.0], y = [0.0, 0.0, 0.0, 1.0], g = [0.0, 0.0, .5, .5];
  List<double> way(List<(double, List<double>)> w) {
    if (alt <= w.first.$1) return w.first.$2;
    for (var i = 1; i < w.length; i++) {
      final (lo, a) = w[i - 1];
      final (hi, b) = w[i];
      if (alt > hi) continue;
      final t = (alt - lo) / (hi - lo);
      return [for (var k = 0; k < 4; k++) a[k] + (b[k] - a[k]) * t];
    }
    return w.last.$2;
  }

  final up = way(const [(-12.0, n), (-6.0, d), (.5, r), (25.0, y)]), down = way(const [(-12.0, n), (-5.0, d), (3.0, g), (25.0, y)]);
  var x = (.5 + .5 * math.sin(hour * math.pi / 180) / math.sin(22.5 * math.pi / 180)).clamp(0.0, 1.0);
  x = x * x * (3 - 2 * x);
  final t = [for (var k = 0; k < 4; k++) up[k] + (down[k] - up[k]) * x];
  if (!dim) return t;
  // a dark phone by day: the deep day skies keep white words, so the painting is not midday's bright one either
  final lit = t[2] + t[3];
  return [t[0], t[1] + lit * termDimDusk, t[2] * (1 - termDimDusk), t[3] * (1 - termDimDusk)];
}

/// How much of dusk's painting a dark phone's day has.
const termDimDusk = .55;

class _ArtPainter extends CustomPainter {
  final String term;
  final SkyTheme sky;
  final List<double> tones;
  final List<ui.Image?> pics, layers;
  _ArtPainter(this.term, this.sky, this.tones, this.pics, this.layers);

  // the light round the disc at night, dusk, sunrise and midday: its colour, how strong, and how far (in radii)
  static const _halo = [(Color(0xFFFFEFC8), .34, 1.75), (Color(0xFFFFA45A), .5, 2.1), (Color(0xFFFFD9A0), .65, 2.2), (Color(0xFFFFF1CC), .7, 2.3)];

  /// Pictures laid one over another so that together they are one whole picture: the first that shows is drawn in full
  /// and each after it as strong as its share of what has been drawn so far.
  void _stack(List<(ui.Image?, double)> of, void Function(ui.Image img, double a) draw) {
    var sum = 0.0;
    for (final (img, w) in of) {
      if (w <= 0) continue;
      sum += w;
      if (img != null) draw(img, (w / sum).clamp(0.0, 1.0));
    }
  }

  @override
  void paint(Canvas c, Size z) {
    final k = z.width / TermArt.w, frame = Rect.fromLTWH(0, 0, z.width, TermArt.h * k);
    c.drawRect(Offset.zero & z, Paint()..color = sky.bands.last);
    c.drawRect(frame, Paint()..shader = sky.gradient.createShader(frame));
    final o = TermArt.disc * k, r = TermArt.r * k;
    // the light round the disc
    var hc = const Color(0x00000000), ho = 0.0, hk = 0.0;
    for (var i = 0; i < 4; i++) {
      final (col, op, far) = _halo[i];
      hc = Color.from(alpha: 1, red: hc.r + col.r * tones[i], green: hc.g + col.g * tones[i], blue: hc.b + col.b * tones[i]);
      ho += op * tones[i];
      hk += far * tones[i];
    }
    c.drawCircle(
      o,
      r * hk,
      Paint()..shader = ui.Gradient.radial(o, r * hk, [hc.withValues(alpha: ho), hc.withValues(alpha: ho * .3), hc.withValues(alpha: 0)], const [0, .5, 1]),
    );
    // the disc: the Sun of midday, of sunrise and of dusk, and the Moon
    final box = Rect.fromCircle(center: o, radius: r);
    c.save();
    c.clipPath(Path()..addOval(box));
    _stack([(pics[1], tones[3]), (pics[2], tones[2]), (pics[3], tones[1]), (pics[0], tones[0])], (img, a) {
      c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), box, Paint()
        ..color = Color.fromRGBO(0, 0, 0, a)
        ..filterQuality = FilterQuality.medium);
    });
    c.restore();
    // the land and the season's thing across the disc
    _stack([(layers[3], tones[3]), (layers[2], tones[2]), (layers[1], tones[1]), (layers[0], tones[0])], (img, a) {
      c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), frame, Paint()
        ..color = Color.fromRGBO(0, 0, 0, a)
        ..filterQuality = FilterQuality.medium);
    });
    // the paper: a soft mottle under everything's colours and a fine grain over them
    final deep = (tones[0] + tones[1]).clamp(0.0, 1.0);
    if (pics[4] case final m?) {
      c.drawImageRect(m, Rect.fromLTWH(0, 0, m.width.toDouble(), m.height.toDouble()), frame, Paint()
        ..blendMode = BlendMode.softLight
        ..color = Color.fromRGBO(0, 0, 0, .32 + .18 * deep)
        ..filterQuality = FilterQuality.medium);
    }
    if (pics[5] case final g?) {
      final m4 = Float64List.fromList([.5, 0, 0, 0, 0, .5, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]); // the grain was made for two pixels a point
      c.drawRect(frame, Paint()
        ..shader = ui.ImageShader(g, TileMode.repeated, TileMode.repeated, m4)
        ..color = const Color.fromRGBO(0, 0, 0, .16));
    }
    // a dark sky is a little deeper at the very top, under the clock and the battery
    if (sky.dark) {
      final top = Rect.fromLTWH(0, 0, z.width, 70);
      c.drawRect(top, Paint()..shader = ui.Gradient.linear(top.topCenter, top.bottomCenter, [const Color(0x8C080C2C), const Color(0x00080C2C)]));
    }
  }

  @override
  bool shouldRepaint(_ArtPainter o) {
    if (o.term != term || o.sky != sky) return true;
    for (var i = 0; i < 4; i++) {
      if (o.tones[i] != tones[i] || !identical(o.layers[i], layers[i])) return true;
    }
    for (var i = 0; i < pics.length; i++) {
      if (!identical(o.pics[i], pics[i])) return true;
    }
    return false;
  }
}
