// 轻伴's night sky on Today (0.294.0): the real stars over her city, glowing and twinkling.
//
// Tengbo, 2026-12-22, on the 70 white dots Today had: "月亮背景后的星空 … 我一直都不是很满意 它完全现在没有这个星空的感觉
// 对我看来只是点 没有这种blingbling的感觉", and from a page that moves (会闪的星, 加一条银河, 头顶真实的星) picked
// "丙 头顶真实的星". The stars are the ones the eye can see from a dark place (core/stars.dart), where they stand just
// now over the place the sky already comes from, as large as they are bright and in their own colour, each breathing
// on its own rhythm, and now and then one flares for a second. Since 0.299.0 they twinkle at "活一档": the slow breath
// of the first build read as a still picture ("它不闪的时候像一张壁纸，像是个假的星空一样 … 需要更加的活跃一点"), so the
// breath is about twice as fast, the brighter stars carry a quick shimmer and one flares about every 1.4 seconds;
// he picked it over "活两档", where every star shimmers.
//
// What stays out, so Today stays calm: nothing crosses the sky (no shooting star; the stars themselves turn with the
// Earth, a point or two a minute), no sound and no buzz, and with Reduce Motion or with the switch off they stand
// still. In Low Power Mode they twinkle too since 0.328.1 (Tengbo, 2026-12-28: "晚上夜空 不能只在 取消low power mode时候
// 才闪亮 请取消这个 对于bluemoon和轻伴"). Bluemoon has them too since 0.297.0 (Tengbo, 2026-12-22: "我想把这个星空也更新到bluemoon 上"),
// in its own sky box at the top of the screen.
//
// Since 0.300.0 the sky can be read as the real one. Tengbo, the same evening: "你之前说 就是现在的星空 是真实的天空星空
// 不过 我完全看不出这个是真实星空 … 它看起来 毫无关系 就很普通", and a friend had asked for the Milky Way. What was wrong:
// the view never turned, so on the launch nights Orion and Sirius stood behind the moon; bright and faint stars were
// drawn nearly alike; and nothing was there that only a real sky has. From a page that moves (现在, 亮暗拉开, 转向猎户座,
// with the lines on a held finger) he picked "转向星座 + 按住看连线": the view is wider and turns to the figure of the
// season people know best, keeping it beside the moon; the bright stars are larger and the faint ones smaller and
// many more, down to what a dark sky shows the eye; the Milky Way is a faint light where it really is; and while a
// finger rests on the sky, the lines and names of the constellations people know come up, and go when it lifts.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../core/sky_figures.g.dart';
import '../core/stars.dart';
import '../native/device.dart';
import 'theme.dart';
import 'today_parts.dart';

/// The switches and the numbers of 轻伴's night sky.
class QbSky {
  /// The real stars at all (false: the old dots), and whether they twinkle.
  static bool real = true, twinkle = true;

  /// How much of the stars shows for a sky that shows [stars] of the old dots. The season's paper night held the dots
  /// at half; real stars already come faint and few are bright, so there they show in full as soon as it is night.
  static double show(double stars, bool paper) => paper ? math.min(1.0, stars * 2) : stars;

  /// Each part of what makes the sky readable as the real one (0.300.0), by itself: the view turns to the season's
  /// figure ([turns]), the Milky Way ([milky]), and the lines and names while the sky is held ([lines]).
  static bool turns = true, milky = true, lines = true;

  /// Which way the sky is looked at when no figure people know is up: to the south-west, well up. With a figure up, the
  /// view turns to the left of it until it stands beside the moon (core/stars.dart, [skyAim]).
  static const az = 222.0, alt = 54.0;

  /// How much sky a point of screen is: 237 points a radian on a screen 393 wide (about 95 degrees from side to side;
  /// 363 points and 62 degrees until 0.300.0, too little for a figure and its neighbours to stand beside the moon),
  /// more on a wider one, so every phone sees the same piece of sky.
  static const scale = 237 / 393;

  /// The Milky Way's light at its brightest, as a share of full white added to the sky; and the most of its own
  /// brightness that counts, so the heart of the galaxy on a summer night is a light too and not a cloud.
  static const milkyGain = .42, milkyTop = .6;

  /// The Milky Way is worked out on a net this many points wide, and fades in over [milkyRim] points outside the
  /// moon's clearing, over the last [milkyFoot] above the foot of the sky and over [milkyRise] degrees above the ground.
  static const milkyNet = 12.0, milkyRim = 30.0, milkyFoot = 70.0, milkyRise = 14.0;

  /// How long a finger rests on the sky before the lines come, and how fast they come and go (a step a picture).
  static const holdFor = Duration(milliseconds: 300);
  static const holdStep = .25;

  /// When the view changes over to another figure the sky dims and comes back, this many seconds each way; nothing
  /// slides or turns before the eye.
  static const changeFor = .7;

  /// The names of the figures whose lines are drawn, in English and 中文.
  static const names = <String, (String, String)>{
    'Ori': ('Orion', '猎户座'), 'Tau': ('Taurus', '金牛座'), 'Gem': ('Gemini', '双子座'), 'CMa': ('Canis Major', '大犬座'), 'CMi': ('Canis Minor', '小犬座'),
    'Leo': ('Leo', '狮子座'), 'Aur': ('Auriga', '御夫座'), 'Per': ('Perseus', '英仙座'), 'Cas': ('Cassiopeia', '仙后座'), 'UMa': ('Ursa Major', '大熊座'),
    'UMi': ('Ursa Minor', '小熊座'), 'Cyg': ('Cygnus', '天鹅座'), 'Lyr': ('Lyra', '天琴座'), 'Aql': ('Aquila', '天鹰座'), 'Sco': ('Scorpius', '天蝎座'),
    'Sgr': ('Sagittarius', '人马座'), 'Peg': ('Pegasus', '飞马座'), 'And': ('Andromeda', '仙女座'), 'Boo': ('Boötes', '牧夫座'), 'Vir': ('Virgo', '室女座'),
    'Ari': ('Aries', '白羊座'), 'Cnc': ('Cancer', '巨蟹座'), 'Psc': ('Pisces', '双鱼座'), 'Cap': ('Capricornus', '摩羯座'), 'Aqr': ('Aquarius', '宝瓶座'),
    'Lib': ('Libra', '天秤座'), 'CrB': ('Corona Borealis', '北冕座'), 'Her': ('Hercules', '武仙座'), 'Cru': ('Southern Cross', '南十字座'),
  };

  /// Where the view's centre falls between the top of the screen and the foot of the sky.
  static const eye = 240 / 456;

  /// The stars are redrawn twenty times a second while they twinkle, by a timer and not by the screen's own clock, so
  /// the phone draws twenty pictures a second for them and not sixty or more.
  static const step = Duration(milliseconds: 50);

  /// The stars fade out over the last points above the foot of the sky, and from the moon's clearing outwards.
  static const fade = 56.0, rim = 20.0;

  /// How a star twinkles. Its breath: one in [breath].$1 seconds and up to [breath].$2 more, under a slower swell
  /// ([swellT], the same way), from full down by its own depth and [deeper]. Over that, on the stars brighter than
  /// magnitude [shimmerMag], a quick shimmer that takes up to [shimmer] of the light away, two fine waves ([quickA],
  /// [quickB], seconds) that never fall in step, as the air does to a real star.
  static const breathT = (1.4, 2.2), swellT = (3.0, 4.0), deeper = .1;
  static const shimmer = .24, shimmerMag = 3.6, quickA = (.42, .5), quickB = (.67, .6);

  /// A star flares about once in this many seconds, for [flareFor] seconds, [flareGain] brighter at its height; and
  /// [flares] of them go their own ways at once.
  static const flareEvery = 1.4, flareFor = .9, flareGain = 1.0, flares = 1;

  /// How large a star is drawn (its core's radius is .62 of this) and how strong, by its magnitude. Since 0.300.0 as
  /// the eye has it: each magnitude is two and a half times fainter, so the few bright stars are large and the many
  /// faint ones fine dust, and a figure's shape stands out of them. (Until then the size fell by the same step for each
  /// magnitude, and a star of magnitude 2 was only twice one of magnitude 4.)
  static double size(double mag) => math.min(3.4, .31 + 2.48 * math.pow(10, -.2 * mag));
  static double strength(double mag) => (1.3 - .2 * mag).clamp(.14, 1.0);

  /// A star this bright or brighter carries a small cross of light, and one fainter than [soft] has no glow round it,
  /// only its point (there are a thousand of those in view; they are drawn together, see [QbStarsPainter.paint]).
  static const cross = 1.7, soft = 4.6;

  /// Which of the five tints a star takes, by its colour index. On the season's paper the sky keeps to warm cream and
  /// a little gold; the everyday blue night may be cooler. The reddest (Betelgeuse, Antares, Aldebaran) are orange in
  /// both, since 0.300.0: a figure is known by its colours too.
  static int tint(double bv, bool warm) => bv > 1.35 ? 4 : (warm ? (bv > 1.1 ? 2 : (bv > .5 ? 1 : (bv < 0 ? 3 : 0))) : (bv > 1.1 ? 2 : (bv < .05 ? (bv < -.1 ? 3 : 1) : (bv > .6 ? 2 : 0))));
  static const warmTints = [Color(0xFFFFF6E6), Color(0xFFFFECD0), Color(0xFFFFE0AA), Color(0xFFF4EEE8), Color(0xFFFFC492)];
  static const coolTints = [Color(0xFFFFFFFF), Color(0xFFE2ECFF), Color(0xFFFFF4E0), Color(0xFFC8DCFF), Color(0xFFFFCCA0)];

  /// The colour of the Milky Way's light and of the figures' lines and names: the sky's own pale tint.
  static const warmHaze = Color(0xFFFFE8CD), coolHaze = Color(0xFFCEDCFF);

  /// How much of a star at [p] shows: none on the moon ([disc], [discR]), all of it [rim] points outside its clearing,
  /// and fading to none over the last [fade] points above [floor], where the page's card begins. Where the stars go on
  /// behind a glass card, whose top is at [open] (0.336.0), only [through] of a star's light comes through it.
  static double mask(Offset p, Offset disc, double discR, double floor, [double? open]) {
    final d = (p - disc).distance;
    final hole = ((d - discR) / rim).clamp(0.0, 1.0);
    final foot = ((floor - p.dy) / fade).clamp(0.0, 1.0);
    return hole * foot * (1 - (1 - through) * behind(p.dy, open));
  }

  /// How far a star at height [y] of the page is behind the card's glass, whose top is at [open]: 0 in the open sky,
  /// 1 from the card's top down, reached over the last [throughOver] points above it.
  static double behind(double y, double? open) => open == null ? 0 : ((y - open) / throughOver + 1).clamp(0.0, 1.0);

  /// How much of a star's light comes through the card's glass ([through]), and the most any one star shows there
  /// ([throughTop]): the brightest are held back, so the card's small words read over them too. Measured on real
  /// pages through a year of nights: with all of the light the small words fell to 3 to 1 over a bright star; so
  /// they keep about 4.2 to 1 over the brightest, and the large ones 7 to 1. A star behind the card never flares (a
  /// flare is for a star that shows more than half of itself).
  static const through = .8, throughTop = .42, throughOver = 16.0;

  // a number between 0 and 1 that is always the same for the same star
  static double _h(int i, double a, double b) {
    final v = math.sin(i * a) * b;
    return v - v.floorToDouble();
  }

  /// How bright star [i] of magnitude [mag] is at [t] seconds, as a share of its own strength (about .4 to 1): its
  /// breath and, on the brighter ones, the quick shimmer, never in step with its neighbours. Standing still it is .8.
  static double breath(int i, double mag, double? t) {
    if (t == null) return .8;
    final f = _h(i, 12.9898, 43758.5453), f2 = _h(i, 78.233, 12543.21);
    final amp = (mag < 1.2 ? .34 : (mag < 3 ? .4 : .3)) + deeper;
    final slow = 1 - amp + amp * (.5 + .5 * math.sin(2 * math.pi * t / (breathT.$1 + f * breathT.$2) + f * 6.28)) * (.7 + .3 * math.sin(2 * math.pi * t / (swellT.$1 + f2 * swellT.$2) + f2 * 6.28));
    if (shimmer <= 0 || mag >= shimmerMag) return slow;
    final f3 = _h(i, 39.3467, 9173.11), f4 = _h(i, 57.113, 26651.7);
    return slow * (1 - shimmer * (.5 + .27 * math.sin(2 * math.pi * t / (quickA.$1 + f3 * quickA.$2) + f3 * 6.28) + .23 * math.sin(2 * math.pi * t / (quickB.$1 + f4 * quickB.$2) + f4 * 6.28)));
  }

  /// Which of [n] stars flares at [t] seconds and how far the flare has come (0 to 1 and back), or null when none does.
  /// [way] is which of the [flares] it is: each keeps its own time and picks its own stars.
  static ({int k, double v})? flare(double? t, int n, [int way = 0]) {
    if (t == null || n <= 0) return null;
    final at = t + way * flareEvery * .47, slot = (at / flareEvery).floor();
    final q = (at - slot * flareEvery - _h(slot + 1 + way * 17, 3.7717, 9631.17) * (flareEvery - flareFor)) / flareFor;
    if (q <= 0 || q >= 1) return null;
    return (k: (_h(slot + 1 + way * 31, 91.3458, 47453.5453) * n).floor().clamp(0, n - 1), v: math.sin(math.pi * q));
  }
}

/// One figure's lines as the page shows them, and where its name stands (null: no room for it).
typedef SkyFigureLines = ({String id, String name, List<List<Offset>> lines, Offset? nameAt});

/// The sky as it is looked at for one second: which way, to which figure (null for the plain way), and its stars in
/// points from the sky's top left.
class QbLook {
  final SkyView view;
  final String? figure;
  final List<SkyStar> stars;
  final double w, floor, discR;

  /// Where the open sky ends: the figures' lines and names keep above it. The sky's foot, but where the stars go on
  /// behind a glass card (0.336.0), whose top it is.
  final double open;
  final Offset disc;
  QbLook._(this.view, this.figure, this.stars, this.w, this.floor, this.disc, this.discR, this.open);

  double get _r => w * QbSky.scale;
  Offset get _mid => Offset(w / 2, floor * QbSky.eye);

  /// Where a place on the sphere falls on the page, or null when it is behind the viewer or under the ground.
  Offset? spot(double ra, double dec, {double above = 0}) {
    final p = view.spot(ra, dec);
    return p == null || p.up < above ? null : Offset(_mid.dx + p.x * _r, _mid.dy + p.y * _r);
  }

  ({Float32List at, Float32List v, Uint16List tri})? _band;

  /// The Milky Way over this sky: a net of points ([at], x and y one after the other), how bright it is at each ([v],
  /// 0 to [QbSky.milkyTop]) and the net's triangles. Nothing on the moon, at the foot of the sky or near the ground.
  ({Float32List at, Float32List v, Uint16List tri}) get band {
    if (_band != null) return _band!;
    final nx = (w / QbSky.milkyNet).ceil() + 1, ny = (floor / QbSky.milkyNet).ceil() + 1, r = _r, mid = _mid;
    final at = Float32List(nx * ny * 2), v = Float32List(nx * ny), tri = Uint16List((nx - 1) * (ny - 1) * 6);
    for (var j = 0; j < ny; j++) {
      for (var i = 0; i < nx; i++) {
        final x = i * w / (nx - 1), y = j * floor / (ny - 1), n = j * nx + i;
        at[n * 2] = x;
        at[n * 2 + 1] = y;
        final m = ((Offset(x, y) - disc).distance - discR) / QbSky.milkyRim, f = (open - y) / QbSky.milkyFoot;
        if (m <= 0 || f <= 0) continue;
        final s = view.sky((x - mid.dx) / r, (y - mid.dy) / r), up = (s.up - 2) / QbSky.milkyRise;
        if (up <= 0) continue;
        v[n] = math.min(QbSky.milkyTop, milkyWayAt(s.ra, s.dec)) * math.min(1.0, m) * math.min(1.0, f) * math.min(1.0, up);
      }
    }
    var k = 0;
    for (var j = 0; j < ny - 1; j++) {
      for (var i = 0; i < nx - 1; i++) {
        final a = j * nx + i;
        tri[k++] = a;
        tri[k++] = a + 1;
        tri[k++] = a + nx;
        tri[k++] = a + 1;
        tri[k++] = a + nx + 1;
        tri[k++] = a + nx;
      }
    }
    return _band = (at: at, v: v, tri: tri);
  }

  final Map<Object, List<SkyFigureLines>> _figs = {};

  /// The lines of the figures people know that stand in this sky, and where each one's name goes: in the part of the
  /// figure that shows, at least [nameR] from the moon's centre (the figure the view turned to: just off the moon), on
  /// none of [keep] (the bar at the top, a seal) and on no other name. [width] says how wide a name is. The figure the
  /// view turned to comes first.
  List<SkyFigureLines> figures({required bool zh, required double nameR, required List<Rect> keep, required double Function(String) width}) => _figs[(zh, nameR, Object.hashAll(keep))] ??= () {
        final ids = [if (skyLines.containsKey(figure)) figure!, for (final id in skyLines.keys) if (id != figure) id];
        // first every figure's lines, and which parts of the page they pass through (in squares of 8 points)
        final drawn = <({String id, List<List<Offset>> lines, List<Offset> vis})>[], busy = <int>{};
        for (final id in ids) {
          final lines = <List<Offset>>[];
          var all = 0, inside = 0;
          for (final l in skyLines[id]!) {
            var run = <Offset>[];
            for (var i = 0; i + 1 < l.length; i += 2) {
              all++;
              final p = spot(l[i] / 100, l[i + 1] / 100, above: 1);
              if (p == null) {
                if (run.length > 1) lines.add(run);
                run = <Offset>[];
                continue;
              }
              if (p.dx > 4 && p.dx < w - 4 && p.dy > 4 && p.dy < open - 30) inside++;
              run.add(p);
            }
            if (run.length > 1) lines.add(run);
          }
          // a figure that is mostly off the page or under the ground is left out
          if (lines.isEmpty || inside < math.max(3, .4 * all)) continue;
          final vis = <Offset>[];
          for (final l in lines) {
            for (var i = 1; i < l.length; i++) {
              final n = math.max(1, ((l[i] - l[i - 1]).distance / 5).ceil());
              for (var j = 0; j <= n; j++) {
                final q = Offset.lerp(l[i - 1], l[i], j / n)!;
                if (q.dx > 0 && q.dx < w && q.dy > 0 && q.dy < open - 30 && (q - disc).distance > discR + 7) {
                  vis.add(q);
                  busy.add((q.dy ~/ 8) * 4096 + q.dx ~/ 8);
                }
              }
            }
          }
          drawn.add((id: id, lines: lines, vis: vis));
        }
        // then the names, each beside its figure where no line runs: a name never stands on the shape it names
        final out = <SkyFigureLines>[], put = <(Offset, double)>[];
        for (final f in drawn) {
          final id = f.id, vis = f.vis, name = QbSky.names[id] == null ? '' : (zh ? QbSky.names[id]!.$2 : QbSky.names[id]!.$1);
          Offset? nameAt;
          // enough of it must show for a name to mean something
          if (name.isNotEmpty && vis.length >= 10) {
            final hw = width(name) / 2;
            bool ok(Offset q) {
              if (q.dx < hw + 8 || q.dx > w - hw - 8 || q.dy < 16 || q.dy > open - 46) return false;
              for (final dx in [-hw, 0.0, hw]) {
                final e = q.translate(dx, 0);
                // the figure the view turned to is named wherever it shows; the others keep out of the way
                if ((e - disc).distance < (id == figure ? discR + 14 : nameR)) return false;
                for (final k in keep) {
                  if (k.inflate(8).contains(e)) return false;
                }
              }
              for (final o in put) {
                if ((o.$1.dx - q.dx).abs() < o.$2 + hw + 5 && (o.$1.dy - q.dy).abs() < 17) return false;
              }
              return true;
            }

            final mid = vis.reduce((a, b) => a + b) / vis.length.toDouble();
            var least = 1e9;
            void tryAt(Offset z) {
              if (!ok(z)) return;
              var cost = (z - mid).distance;
              for (var y = z.dy - 8; y <= z.dy + 8; y += 8) {
                for (var x = z.dx - hw - 3; x <= z.dx + hw + 3; x += 8) {
                  if (busy.contains((y ~/ 8) * 4096 + x ~/ 8)) cost += 40;
                }
              }
              if (cost < least) {
                least = cost;
                nameAt = z;
              }
            }

            tryAt(mid);
            for (var i = 0; i < vis.length; i += 2) {
              for (final d in [Offset(0, -14), Offset(0, 14), Offset(hw + 9, 0), Offset(-hw - 9, 0)]) {
                tryAt(vis[i] + d);
              }
            }
            if (nameAt != null) put.add((nameAt!, hw));
          }
          out.add((id: id, name: name, lines: f.lines, nameAt: nameAt));
        }
        return out;
      }();
}

/// The sky in view, worked out once a second at most (the sky turns a quarter of a degree a minute) and kept between
/// the twenty redraws a second.
class QbSkyView {
  Object? _key;
  QbLook? _now, _was;
  double? _changedAt;

  /// The look as it was last worked out.
  QbLook? get look => _now;

  /// The stars over [lat], [lon] at [ms] for a sky [w] wide whose foot is at [floor], in points from its top left, the
  /// moon standing at [disc] with a clearing [discR] wide (left out: where 轻伴's moon stands on a phone that wide). At
  /// [time] seconds of the sky's clock, when it runs: then a change over to another figure is remembered, for [shown].
  /// [open]: where the open sky ends, when that is above the sky's foot ([QbLook.open]).
  List<SkyStar> at(double lat, double lon, int ms, double w, double floor, {Offset? disc, double? discR, double? time, double? open}) {
    final sec = ms ~/ 1000;
    disc ??= Offset(w / 2, floor * .63);
    discR ??= w * .3;
    final place = (lat, lon, w, floor, disc, discR, open), key = (sec, place, QbSky.turns);
    if (key == _key) return _now!.stars;
    final r = w * QbSky.scale, cy = floor * QbSky.eye;
    final way = aim(lat, lon, ms, w, floor, disc, discR), az = way.az, alt = way.alt;
    final look = QbLook._(
      SkyView(lat: lat, lon: lon, ms: ms, az: az, alt: alt),
      way.figure?.id,
      [
        for (final s in starsOver(lat: lat, lon: lon, ms: ms, az: az, alt: alt, halfW: (w / 2 + 10) / r, top: (cy + 10) / r, bottom: (floor - cy) / r)) SkyStar(s.i, w / 2 + s.x * r, cy + s.y * r, s.mag, s.bv),
      ],
      w,
      floor,
      disc,
      discR,
      open ?? floor,
    );
    // the same sky a moment on, looked at another way: it dims and comes back
    final was = _now, same = _key is (int, Object, bool) && (_key! as (int, Object, bool)).$2 == place;
    if (time != null && was != null && same && (was.figure != look.figure || apart(was.view, look.view) > 1.5)) {
      _was = was;
      _changedAt = time;
    } else if (time == null) {
      _was = null;
      _changedAt = null;
    }
    _key = key;
    _now = look;
    return look.stars;
  }

  /// The lowest the view looks on a sky [w] wide whose foot is at [floor], in degrees: at this height the ground
  /// ([skyGround], under which no star is drawn) meets the foot of the sky in the middle of the page, so the stars
  /// reach the card (0.309.0; Tengbo, 2026-12-24, with the sky on his phone: "它好像只占了上半部分 下半部分有点稍微的空
  /// 用月亮来举例的话 好像就占了月亮的一半左右"; the view kept to 40 degrees whatever the page, and on 轻伴's deep sky the
  /// ground then crossed the page half way down the moon, with nothing under it). Never under [skyAimLow]: Bluemoon's
  /// sky box is shallow, so there the height stays 40 on a phone 380 points wide or more and is under 42 on a narrower
  /// one. The stars stay the real ones; a figure that stands low in the sky then stands lower beside the moon than it
  /// is asked to.
  static double low(double w, double floor) {
    final r = w * QbSky.scale, under = floor * (1 - QbSky.eye);
    return (skyGround + 2 * math.atan(under / (2 * r)) * 180 / math.pi).clamp(skyAimLow, skyAimHigh);
  }

  /// Which figure the sky over [lat], [lon] at [ms] turns to and which way it looks then, for a sky [w] wide whose foot
  /// is at [floor] and whose moon stands at [disc], [discR] wide: so that the figure stands beside the moon, its
  /// [SkyFigure.turn] degrees up from straight to the right of the disc and [SkyFigure.reach] radii out, but never off
  /// the page, and never so low that the ground shows over the foot ([low]). With no figure up, or the turning off,
  /// the plain way ([QbSky.az], [QbSky.alt], or as high as [low] asks).
  static ({SkyFigure? figure, double az, double alt}) aim(double lat, double lon, int ms, double w, double floor, Offset disc, double discR) {
    final f = QbSky.turns ? skyFigureAt(lat, lon, ms) : null;
    final r = w * QbSky.scale, cy = floor * QbSky.eye, least = low(w, floor);
    if (f == null) return (figure: null, az: QbSky.az, alt: math.max(QbSky.alt, least));
    final a = f.turn * math.pi / 180, sx = math.min(disc.dx + f.reach * discR * math.cos(a), w - 36), sy = disc.dy - f.reach * discR * math.sin(a);
    final to = skyAim(lat: lat, lon: lon, ms: ms, ra: f.ra, dec: f.dec, x: (sx - w / 2) / r, y: (sy - cy) / r, low: least);
    return (figure: f, az: to.az, alt: to.alt);
  }

  /// How far apart two views look, in degrees.
  static double apart(SkyView a, SkyView b) {
    final r = math.pi / 180;
    final c = math.sin(a.alt * r) * math.sin(b.alt * r) + math.cos(a.alt * r) * math.cos(b.alt * r) * math.cos((a.az - b.az) * r);
    return math.acos(c.clamp(-1.0, 1.0)) / r;
  }

  /// Which look shows at [time] seconds of the sky's clock and how much of it (0 to 1): after a change over, the look
  /// before goes out over [QbSky.changeFor] seconds and the new one comes in over as many. Standing still, the new one.
  ({QbLook look, double a}) shown(double? time) {
    final at = _changedAt, was = _was;
    if (time == null || at == null || was == null) return (look: _now!, a: 1);
    final q = (time - at) / QbSky.changeFor;
    if (q < 0 || q >= 2) {
      _was = null;
      _changedAt = null;
      return (look: _now!, a: 1);
    }
    return q < 1 ? (look: was, a: 1 - q) : (look: _now!, a: q - 1);
  }
}

/// Draws them. It is a [StarsPainter] too, so what asks where the moon's clearing is asks both the same way.
class QbStarsPainter extends StarsPainter {
  final double lat, lon, floor;
  final int ms;
  final bool warm, zh;

  /// The seconds the stars have twinkled for, or null when they stand still.
  final ValueListenable<double>? t;

  /// How far the figures' lines have come up, 0 to 1, or null where the sky cannot be held.
  final ValueListenable<double>? hold;

  /// Where no name may stand, and how far from the moon's centre names keep.
  final List<Rect> keep;
  final double nameR;

  /// What stands in the sky and is not the sky's (a seal): the lines stop short of it.
  final List<RRect> gaps;
  final QbSkyView view;

  /// Where the open sky ends, when the stars go on under it ([QbLook.open]).
  final double? open;
  QbStarsPainter(super.opacity, super.disc, super.discR, {required this.lat, required this.lon, required this.ms, required this.floor, required this.warm, required this.view, this.t, this.hold, this.zh = false, this.keep = const [], this.gaps = const [], double? nameR, this.open})
      : nameR = nameR ?? discR + 14,
        super(repaint: Listenable.merge([t, hold]));

  // a star's light: a bright heart and a soft fall to nothing, drawn at the size of one and stretched to each star's
  static final Map<int, ui.Shader> _glow = {}, _ray = {};
  static ui.Shader _glowOf(Color c) => _glow[c.toARGB32()] ??= ui.Gradient.radial(Offset.zero, 1, [c, c.withValues(alpha: .85), c.withValues(alpha: .22), c.withValues(alpha: .06), c.withValues(alpha: 0)], const [0, .12, .3, .6, 1]);
  static ui.Shader _rayOf(Color c) => _ray[c.toARGB32()] ??= ui.Gradient.linear(const Offset(-1, 0), const Offset(1, 0), [c.withValues(alpha: 0), c.withValues(alpha: .95), c.withValues(alpha: 0)], const [0, .5, 1]);
  // one fine ray, a unit long each way; a glint is two of them crossed
  static final Path _lens = Path()
    ..moveTo(-1, 0)
    ..quadraticBezierTo(0, -.04, 1, 0)
    ..quadraticBezierTo(0, .04, -1, 0)
    ..close();

  // the look that shows just now and how much of it: all of it, but for the second in which the view changes over
  ({QbLook look, double a}) _shown(Size size) {
    view.at(lat, lon, ms, size.width, floor, disc: disc, discR: discR, time: t?.value, open: open);
    return view.shown(t?.value);
  }

  /// What is drawn for each star just now: where, how large, how strong, its tint, its glint's length and strength
  /// (0 for none), and whether it has a glow round it. The painting and the tests both read this.
  List<({Offset at, double r, double a, int tint, double ray, double rayA, bool glow})> marks(Size size) {
    if (opacity <= .01) return const [];
    final shown = _shown(size), stars = shown.look.stars, time = t?.value;
    // only a star that shows may flare, and only one of the brighter ones
    final bright = [
      for (final s in stars)
        if (QbSky.size(s.mag) > .9 && QbSky.mask(Offset(s.x, s.y), disc, discR, floor, open) > .5 && QbSky.behind(s.y, open) < .5) s.i,
    ];
    // which stars flare just now, and how far each has come
    final fl = <int, double>{};
    for (var way = 0; way < QbSky.flares; way++) {
      final f = QbSky.flare(time, bright.length, way);
      if (f != null) fl[bright[f.k]] = math.max(fl[bright[f.k]] ?? 0, f.v);
    }
    final out = <({Offset at, double r, double a, int tint, double ray, double rayA, bool glow})>[];
    // faintest first, so the brightest lie on top
    for (final s in stars.reversed) {
      final p = Offset(s.x, s.y), m = QbSky.mask(p, disc, discR, floor, open);
      if (m <= 0) continue;
      final tw = QbSky.breath(s.i, s.mag, time), f = fl[s.i] ?? 0.0;
      final back = QbSky.behind(p.dy, open);
      final r0 = QbSky.size(s.mag), a = math.min(1 - (1 - QbSky.throughTop) * back, math.min(1.0, QbSky.strength(s.mag) * tw * (1 + f * QbSky.flareGain)) * m) * opacity * shown.a;
      if (a <= .004) continue;
      // the brightest carry a small cross of light, and a flaring star grows one for its second
      final big = s.mag < QbSky.cross, gl = (big ? .35 + .65 * tw : 0.0) + f;
      out.add((at: p, r: r0 * (1 + f * .7), a: a, tint: QbSky.tint(s.bv, warm), ray: gl > .02 ? (big ? 5 + r0 * 3.6 : 5.0) * (.55 + .45 * gl) * (1 + f * .45) : 0.0, rayA: math.min(1.0, a * gl * .9), glow: s.mag < QbSky.soft || f > 0));
    }
    return out;
  }

  /// The Milky Way's light as it is drawn just now: the net's points and how much light each adds (0 to
  /// [QbSky.milkyGain] x [QbSky.milkyTop]), or null when there is none.
  ({Float32List at, Float32List a, Uint16List tri})? milky(Size size) {
    if (!QbSky.milky || opacity <= .01) return null;
    final shown = _shown(size), b = shown.look.band, k = QbSky.milkyGain * opacity * shown.a;
    return (at: b.at, a: Float32List.fromList([for (final v in b.v) v * k]), tri: b.tri);
  }

  // the names as laid out, kept between pictures; laid out afresh when the phone's fonts change
  static final Map<(String, int), TextPainter> _names = {};
  static bool _fonts = false;
  TextPainter _name(String s, Color c) {
    if (!_fonts) {
      _fonts = true;
      PaintingBinding.instance.systemFonts.addListener(_names.clear);
    }
    return _names[(s, c.toARGB32())] ??= _lay(s, c);
  }

  static TextPainter _lay(String s, Color c) => TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontFamily: kFont, fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 0, height: 1.2, color: c.withValues(alpha: .86))),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();

  /// The figures' lines and names as they show just now, and how much of them (0: none, the sky is not held).
  ({List<SkyFigureLines> figures, double a}) lines(Size size) {
    final h = QbSky.lines ? (hold?.value ?? 0.0) : 0.0;
    if (h <= .001 || opacity <= .01) return (figures: const [], a: 0);
    final shown = _shown(size), c = warm ? QbSky.warmHaze : QbSky.coolHaze;
    return (figures: shown.look.figures(zh: zh, nameR: nameR, keep: keep, width: (s) => _name(s, c).width), a: h * opacity * shown.a);
  }

  ui.Vertices? _mesh;
  Object? _meshOf;

  @override
  void paint(Canvas canvas, Size size) {
    final tints = warm ? QbSky.warmTints : QbSky.coolTints, haze = warm ? QbSky.warmHaze : QbSky.coolHaze;
    // behind the stars, the Milky Way: light added to the sky, never a shape with an edge
    final mw = milky(size);
    if (mw != null) {
      final key = (identityHashCode(mw.at), (opacity * view.shown(t?.value).a * 200).round(), warm);
      if (key != _meshOf) {
        final rgb = haze.toARGB32() & 0xFFFFFF;
        _mesh = ui.Vertices.raw(ui.VertexMode.triangles, mw.at, colors: Int32List.fromList([for (final a in mw.a) ((a * 255).round().clamp(0, 255) << 24) | rgb]), indices: mw.tri);
        _meshOf = key;
      }
      canvas.drawVertices(_mesh!, BlendMode.dst, Paint()..blendMode = BlendMode.plus);
    }
    final glow = Paint(), core = Paint(), ray = Paint();
    // the many faint ones are points only: gathered by tint, size and strength and drawn a handful at a time
    final dust = <int, List<double>>{};
    for (final s in marks(size)) {
      final c = tints[s.tint];
      if (!s.glow && s.ray <= 0) {
        (dust[s.tint * 64 + (s.r > .7 ? 32 : 0) + (math.min(1.0, s.a * 1.1) * 31).round()] ??= []).addAll([s.at.dx, s.at.dy]);
        continue;
      }
      canvas.save();
      canvas.translate(s.at.dx, s.at.dy);
      if (s.glow) {
        canvas.save();
        canvas.scale(s.r * 6.5);
        canvas.drawCircle(Offset.zero, 1, glow
          ..shader = _glowOf(c)
          ..color = Color.fromRGBO(255, 255, 255, s.a));
        canvas.restore();
      }
      canvas.drawCircle(Offset.zero, s.r * .62, core..color = c.withValues(alpha: math.min(1.0, s.a * 1.1)));
      if (s.ray > 0) {
        ray
          ..shader = _rayOf(c)
          ..color = Color.fromRGBO(255, 255, 255, s.rayA);
        canvas.scale(s.ray);
        canvas.drawPath(_lens, ray);
        canvas.rotate(math.pi / 2);
        canvas.drawPath(_lens, ray);
      }
      canvas.restore();
    }
    final dot = Paint()..strokeCap = StrokeCap.round;
    dust.forEach((k, at) {
      dot
        ..color = tints[k ~/ 64].withValues(alpha: (k % 32) / 31)
        ..strokeWidth = (k & 32) != 0 ? 1.02 : .8;
      canvas.drawRawPoints(ui.PointMode.points, Float32List.fromList(at), dot);
    });
    // over the stars, while the sky is held: the figures' lines and names
    final fg = lines(size);
    if (fg.a > .001) {
      final floor = open ?? this.floor;
      canvas.saveLayer(Offset.zero & Size(size.width, floor), Paint()..color = Color.fromRGBO(255, 255, 255, fg.a));
      canvas.save();
      // behind the moon, and gone before the card
      canvas.clipPath(Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & Size(size.width, floor))
        ..addOval(Rect.fromCircle(center: disc, radius: discR + 7)));
      final fade = Offset(0, floor - 70), end = Offset(0, floor - 8);
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .75
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final f in fg.figures) {
        // the figure the view turned to stands out a little
        final top = f.id == view.shown(t?.value).look.figure ? .72 : .5;
        line.shader = ui.Gradient.linear(fade, end, [haze.withValues(alpha: top), haze.withValues(alpha: 0)]);
        final path = Path();
        for (final l in f.lines) {
          path.addPolygon(l, false);
        }
        canvas.drawPath(path, line);
      }
      canvas.restore();
      // each name in a gap of its own in the lines
      final gap = Paint()
        ..blendMode = BlendMode.dstOut
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
      for (final g in gaps) {
        canvas.drawRRect(g, gap);
      }
      for (final f in fg.figures) {
        if (f.nameAt == null) continue;
        final tp = _name(f.name, haze);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: f.nameAt!, width: tp.width + 10, height: 18), const Radius.circular(9)), gap);
      }
      for (final f in fg.figures) {
        if (f.nameAt == null) continue;
        final tp = _name(f.name, haze);
        tp.paint(canvas, f.nameAt! - Offset(tp.width / 2, tp.height / 2));
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(StarsPainter o) =>
      o is! QbStarsPainter || o.opacity != opacity || o.disc != disc || o.discR != discR || o.ms ~/ 1000 != ms ~/ 1000 || o.lat != lat || o.lon != lon || o.floor != floor || o.open != open || o.warm != warm || o.t != t || o.hold != hold || o.zh != zh || o.nameR != nameR || !listEquals(o.keep, keep) || !listEquals(o.gaps, gaps);
}

/// The clock a sky of 轻伴 lives by: a timer and not the screen's own clock, so the phone draws [step]'s few pictures a
/// second for it and not sixty or more. It runs only while the sky asks for it, the page is the one in front, the app
/// is open and nothing asks for stillness (Reduce Motion). The night's stars and the day's light (qb_day.dart) each
/// keep one; the day's light also rests in Low Power Mode ([sparing]), the stars do not (0.328.1).
mixin QbSkyClock<T extends StatefulWidget> on State<T>, WidgetsBindingObserver {
  /// Seconds the clock has run.
  final clock = ValueNotifier<double>(0);
  Timer? _timer;
  bool _saving = false, _front = true;

  /// How long between two pictures.
  Duration get step;

  /// Whether this sky stands still while the phone saves its battery.
  bool get sparing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final at = SchedulerBinding.instance.lifecycleState;
    _front = at == null || at == AppLifecycleState.resumed;
    _askPower();
  }

  // asked when the sky first shows and each time the app comes back to the front, which is also what an iPhone does
  // to an app when its owner opens Control Centre to turn Low Power Mode on
  void _askPower() {
    if (!sparing) return;
    Device.lowPower().then((v) {
      if (mounted && v != _saving) setState(() => _saving = v);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final front = state == AppLifecycleState.resumed;
    if (front) _askPower();
    if (front != _front) setState(() => _front = front);
  }

  /// Called from build: runs the clock if the sky [wants] it and nothing forbids it, stops it otherwise, and says
  /// which.
  bool keep(BuildContext context, bool wants) {
    final on = wants && _front && !_saving && TickerMode.valuesOf(context).enabled && !MediaQuery.of(context).disableAnimations;
    if (on && _timer == null) {
      _timer = Timer.periodic(step, (_) => clock.value += step.inMilliseconds / 1000);
    } else if (!on && _timer != null) {
      _timer!.cancel();
      _timer = null;
    }
    return on;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    clock.dispose();
    super.dispose();
  }
}

/// The night sky itself: the painter, and the clock its stars twinkle by. The clock runs only while the stars show,
/// the page is the one in front, the app is open, and nothing asks for stillness. While [held] says a finger rests on
/// the sky, the figures' lines and names come up (at once where nothing may move), and go when it lifts.
class QbStars extends StatefulWidget {
  final double opacity, discR, floor, lat, lon;
  final Offset disc;
  final int ms;
  final bool warm, zh;
  final ValueListenable<bool>? held;
  final List<Rect> keep;
  final List<RRect> gaps;
  final double? nameR;

  /// Where the open sky ends, when the stars go on under it, behind a glass card ([QbLook.open]).
  final double? open;
  const QbStars({super.key, required this.opacity, required this.disc, required this.discR, required this.floor, required this.lat, required this.lon, required this.ms, required this.warm, this.zh = false, this.held, this.keep = const [], this.gaps = const [], this.nameR, this.open});

  @override
  State<QbStars> createState() => _QbStarsState();
}

class _QbStarsState extends State<QbStars> with WidgetsBindingObserver, QbSkyClock<QbStars> {
  final _view = QbSkyView();
  final _lines = ValueNotifier<double>(0);
  bool _runs = false;

  @override
  Duration get step => QbSky.step;

  @override
  bool get sparing => false;

  @override
  void initState() {
    super.initState();
    widget.held?.addListener(_heldNow);
    clock.addListener(_tick);
  }

  @override
  void didUpdateWidget(QbStars old) {
    super.didUpdateWidget(old);
    if (old.held != widget.held) {
      old.held?.removeListener(_heldNow);
      widget.held?.addListener(_heldNow);
      _heldNow();
    }
  }

  // with no clock (Reduce Motion) the lines are there or not; with one they come and go in steps
  void _heldNow() {
    if (!_runs) _lines.value = widget.held?.value ?? false ? 1 : 0;
  }

  void _tick() {
    final to = widget.held?.value ?? false ? 1.0 : 0.0;
    if (_lines.value != to) _lines.value = to > _lines.value ? math.min(1.0, _lines.value + QbSky.holdStep) : math.max(0.0, _lines.value - QbSky.holdStep);
  }

  @override
  void dispose() {
    widget.held?.removeListener(_heldNow);
    clock.removeListener(_tick);
    _lines.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = keep(context, QbSky.twinkle && widget.opacity > .01);
    if (on != _runs) {
      _runs = on;
      if (!on) _lines.value = widget.held?.value ?? false ? 1 : 0;
    }
    return RepaintBoundary(
      child: CustomPaint(
        key: const ValueKey('stars'),
        painter: QbStarsPainter(widget.opacity, widget.disc, widget.discR, lat: widget.lat, lon: widget.lon, ms: widget.ms, floor: widget.floor, open: widget.open, warm: widget.warm, view: _view, t: on ? clock : null, hold: widget.held == null ? null : _lines, zh: widget.zh, keep: widget.keep, gaps: widget.gaps, nameR: widget.nameR),
        child: const SizedBox.expand(),
      ),
    );
  }
}

/// A finger resting on the sky: a long press that takes only a touch [allow] lets in (the open sky; not the moon, a
/// seal, the bar or the card), so a tap or a hold on anything else is that thing's own as before.
class SkyHoldRecognizer extends LongPressGestureRecognizer {
  /// Whether a touch that comes down here may be a hold on the sky. Set afresh each time the page is built, since
  /// where the open sky is (and whether it is night) changes while the recognizer lives on.
  bool Function(Offset global) allow;
  SkyHoldRecognizer({required this.allow}) : super(duration: QbSky.holdFor);

  @override
  bool isPointerAllowed(PointerDownEvent event) => allow(event.position) && super.isPointerAllowed(event);
}
