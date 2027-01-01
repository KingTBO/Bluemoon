part of 'days.dart';

// 轻伴's Days of 0.317.0 (Tengbo, 2026-12-26: "彻彻底底的大改日子这一页 … 这个页面 一点也不热闹 一点不personal … 是用户最需要去
// 了解它自身的一个地方 … 把数据拆分成一个个的组件一样的模块化 … 日历 … 更简约大气 但是要有一种数据的层次感 … 统计你燃脂有多久
// … 体重的统计 … 卡片展开的动画 … 弧尺"). From three ways drawn as a page that can be used he took "甲 组件墙" with "乙"'s
// large date over the calendar ("我非常喜欢甲 … 我很喜欢 乙的这个就是选择这个日期 然后有这个大数字 在上面 … 两者结合一下"):
//
//   her name and the day; the total and the count, each with its own label; four tiles that open where they stand
//   (this week, fat burning, the average, her weight on a scale); then the calendar on the page itself: the day she
//   picked as a large number, the month as dots, and that day's fast as a line of time.
//
// Since 0.318.0 each tile wears its own colour of Today's sky ([DaysSky]); the calendar under them stays ink.
//
// Its limits. Fat burning is counted only up to her own goal, with no record, no longest and nothing to compare, never
// in Care mode and never on a plan of 12 hours or less. Her weight is hers alone: never shared, never in Care mode, no
// reminder to weigh, no number for what changed (that and a trend wait for the membership), and the needle makes no
// sound. Nothing here counts down, nothing is red for an early end, and the streak stays on Today. Bluemoon keeps its
// Days until Tengbo asks.

/// The page's few colours beside the phone's own: ink where Days had the yellow, the body's warm orange for fat
/// burning and today, and the ruler's seal red for the needle alone.
/// 轻伴's Days in 节后轻断季 is a 黄历 (0.324.0; Tengbo, 2026-12-27: "我觉得现在这个日子设计的不错 … 把这个设计成节后轻断季的模版
/// 和颜色和模式", and from three ways on real pages: "我更倾向于丙 因为丙更有节日的感觉 不过 我觉得在日历上 二月下面 就直接写2027就好
/// 不用再写别的了 不然太多了"). The page of 0.317 keeps its parts and wears the season: the paper (warm ink at night, as setup
/// and Today's night have it), the numbers in Song, a fine seal line round the cards, and the month as a 黄历 page: the
/// red head with the month over the year (a seal line at night, his pick of 2026-12-10), the chosen day large and seal
/// red, a lantern for each day of the season, lit by a fast, and 墨 dots for the other days. The greeting's small line
/// says the season once, 「节后轻断 · 第 7 天」. The tiles' pictures are ink, as the season had them (the 雾色 skies are the
/// everyday page's), and fat burning keeps the body's orange.
///
/// He did not pick "甲 素纸" (the 雾色 tiles and dots on the paper) nor "乙 金月" (a gold moon for a day with a fast and
/// no lanterns), and under the month he wanted the year alone, not 「2027 · 丁未年正月」: the 农历 stands beside the
/// large day.
///
/// Since 0.335.0 the page follows the everyday one ([sky]; Tengbo, 2026-12-29, with that one on Today's sky since 0.332.0:
/// "那我们的节后轻断季 日子也要改了吧", and from two ways on real pages "甲 月历直接在纸上" over the same page with the month still a
/// 黄历 card with its red head): the ground is the season's Today, cream paper by day and its ink night, by the real sky
/// and not by the phone's light or dark (so the warm brown night of 0.324 went); the totals stand large on the paper in
/// Song, 这一周 is gone, the cards are Today's own with no seal line round them, and the month stands on the paper as it
/// does every day. What is left of the season is the paper, Song, the large seal red day and the lanterns.
class DaysSeason {
  /// Off: the season's Days of 0.323 (the grey page, white tiles and the calendar card with its yellow dots).
  static const on = true;

  /// Off: the 黄历 page of 0.324 to 0.334 (four tiles with a seal line, the totals in a card, the month a card with a
  /// red head).
  static bool sky = true;

  static bool at(Store s, int now) => on && s.springLook(now);

  /// A day with a fast that is not a day of the season: 墨 with a cream number on the paper, and the other way round
  /// on the ink night, a soft cream with a 墨 number. The first night dots (0.324.0, 6B5F52) stood at 2.3 to 1 on
  /// their card and sank into it (Tengbo, 2026-12-27: "不突出了一下子").
  static Color dot(bool dark) => dark ? const Color(0xFFDCCFB8) : const Color(0xFF3A302A);
  static Color dotOn(bool dark) => dark ? const Color(0xFF2A221C) : const Color(0xFFFBF6EC);
  static Color dotSoft(bool dark) => dot(dark).withValues(alpha: dark ? .2 : .14);

  /// The fine seal line round the page's cards.
  static Color hair(bool dark) => (dark ? SpringColors.nightSeal : SpringColors.seal).withValues(alpha: dark ? .3 : .2);

  /// The numbers of the page, in Song.
  static const song = 'QingbanSong';

  /// The month's grid stands this far inside the 黄历 card.
  static const gridSide = 6.0;
}

/// The season's colours in the phone's roles: the paper, a white card on it, warm ink, and at night warm ink paper
/// with cream words (the colours of `CnBodyLook` on the season's sheets).
class _SeasonPalette extends Palette {
  const _SeasonPalette(super.dark);
  @override
  Color get bg => dark ? SpringColors.nightPaper : const Color(0xFFFBF6EC);
  @override
  Color get card => dark ? const Color(0xFF302A22) : const Color(0xFFFFFFFF);
  @override
  Color get label => dark ? SpringColors.nightInk : const Color(0xFF2A221C);
  @override
  Color get label2 => dark ? const Color(0xFFA69C8C) : const Color(0xFF6B5E52);
  @override
  Color get label3 => dark ? const Color(0xFF7A7064) : const Color(0xFFB9AE9B);
  @override
  Color get separator => dark ? const Color(0x24F3EBDD) : const Color(0x242A221C);
  @override
  Color get fill => dark ? const Color(0x14F3EBDD) : const Color(0x0F2A221C);
  @override
  Color get fill2 => dark ? const Color(0x1FF3EBDD) : const Color(0x142A221C);
  @override
  Color get tint => label;
  @override
  Color get onTint => bg;
  @override
  Color get link => label;
}

/// 轻伴's Days stands on Today's sky (0.332.0). Tengbo, 2026-12-28, passing on what people said of the page of
/// 0.320: "日子这个东西 看着有点花里胡哨 但是好像整体和今天的页面不是很搭 … 没有高级感了 我还是有点同意的". Asked what was wrong (too many
/// things equally loud, four kinds of picture each in a colour of its own, colours that were given and not found, and
/// another ground than Today's) he agreed to one page with Today, "好的 我同意", and from real pages picked "丙", the
/// one that also keeps one thing large; then of what that should be: "累计断食时常 应该有一个自己的位置 … 还有总次数 我觉得也很重要",
/// and of the tile 这一周: "我甚至觉得就这一周 就是这个数据 可以不要 因为它给的作用真的不多"; from two last pages he picked "丙二
/// 累计直接站在天上".
///
///  - The ground is Today's sky of that minute with its grain, the cards Today's 浮白 card with its light, the words
///    the sky's own ink, and the tab bar keeps the sky's colours on Days.
///  - The total and the count are written on the sky under the greeting, large, with no card and no 「自 … 起」 (the
///    greeting's 「和轻伴的第 N 天」 says it).
///  - 这一周 is gone: the calendar's own row has those dots, and a tap on a day its hours.
///  - 燃脂时长 and 平均时长 stand side by side; 体重 is a row as wide as the page, the scale beside the words (and so is
///    平均时长 for someone without fat burning).
///  - The four 雾色 hues are gone. The pictures and the calendar's dots are one ink ([ink]); the colours left on the
///    page are the body's orange on fat burning, the needle's red and today's warm ring.
///
/// In 节后轻断季 the same page stands on the season's paper since 0.335.0 ([DaysSeason]). With Increase Contrast the page has the same parts on the phone's
/// own plain ground, with solid cards and ink pictures. Bluemoon's Days is as it was.
class DaysOnSky {
  /// Off: the page of 0.331 (the 雾色 tiles, 这一周 among them, and the totals in a card, on the phone's own ground).
  static bool on = true;

  /// The page's new parts, in the season too unless [DaysSeason.sky] is off.
  static bool lay(Store s, int now) => on && (!s.springLook(now) || (DaysSeason.on && DaysSeason.sky));

  /// The sky itself: not with Increase Contrast, where the plain page reads best.
  static bool at(BuildContext c, Store s, int now) => lay(s, now) && !MediaQuery.highContrastOf(c);

  /// The page's ground: Today's sky from top to horizon, so nothing changes behind the pages on the way from Today.
  ///
  /// Today's bare words stand between the middle of the screen and four fifths down, and the sky's ink is chosen to
  /// read there (bands 6 to 10, `SkyTheme.real`). This page has words from top to foot, so a band on which they would
  /// not read comes as far as it must, and no further: under dark words towards the middle of the sky; under white ones
  /// towards the deep top of it, until they read on a card there too, which is a little lighter than the sky (the
  /// horizon at dusk, and of the dimmed day of a dark phone). At night that is not at all, and at noon a hair at the top.
  static List<Color> bands(SkyTheme c) {
    final b = c.bands, light = Color.fromRGBO(255, 255, 255, _lift);
    // the ink this sky ends on, also while one sky fades into the other and the words are on their way
    final ink = c.dark ? const Color(0xFFFFFFFF) : const Color(0xFF1C1C1E);
    bool ok(Color x) => _reads(ink, x) >= least && (!c.dark || _reads(ink, Color.alphaBlend(light, x)) >= least);
    return [
      for (var i = 0; i < b.length; i++)
        if (!c.dark && i >= 6 && i <= 10) b[i] else _nearest((t) => Color.lerp(b[i], c.dark ? b.first : b[i < 6 ? 6 : 10], t)!, ok),
    ];
  }

  /// How much white Today's card has at its top on a dark sky ([QbLight.card]).
  static const _lift = 0x1F / 255;

  static LinearGradient ground(List<Color> bands) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: bands, stops: SkyTheme.bandStops);

  /// The page's quiet words: Today's, a step stronger where they would not read somewhere on the ground.
  static Color quiet(SkyTheme c, List<Color> bands) {
    final light = Color.fromRGBO(255, 255, 255, _lift);
    return _nearest((t) => Color.lerp(c.ink2, c.ink, t)!, (x) => bands.every((b) => _reads(x, b) >= 4.5 && (!c.dark || _reads(x, Color.alphaBlend(light, b)) >= 4.5)));
  }

  /// What the ink must read at on every part of the ground (a little over 4.5 to 1, so the quiet words have room too).
  static const least = 4.6;

  static double _reads(Color ink, Color on) {
    final a = Color.alphaBlend(ink, on).computeLuminance(), b = on.computeLuminance();
    return (math.max(a, b) + .05) / (math.min(a, b) + .05);
  }

  /// The first colour on the way from 0 to 1 that will do, or the end of the way.
  static Color _nearest(Color Function(double t) at, bool Function(Color) ok) {
    if (ok(at(0))) return at(0);
    var lo = 0.0, hi = 1.0;
    for (var i = 0; i < 9; i++) {
      final m = (lo + hi) / 2;
      ok(at(m)) ? hi = m : lo = m;
    }
    return at(hi);
  }

  /// The one ink of the pictures and of the calendar's dots: the night's own blue by day, the moon's pale light on a
  /// dark sky (a month of white dots glared, 0.320.0).
  static Color ink(bool dark) => dark ? const Color(0xFFCDD6EE) : const Color(0xFF2B3760);

  /// The number on such a dot.
  static Color inkOn(bool dark) => dark ? const Color(0xFF141A38) : const Color(0xFFFFFFFF);

  /// The pale ground of a day that ended early, under the part that is filled.
  static Color inkSoft(bool dark) => ink(dark).withValues(alpha: dark ? .14 : .12);

  /// The corners of a card on the sky.
  static const radius = 22.0;
}

/// Days on Today's sky: the words in the sky's ink, the cards a lift of white. In 节后轻断季 that sky is the season's
/// paper ([season]).
class _OnSkyPalette extends Palette {
  final SkyTheme c;

  /// The ground under the page, top to foot, and its quiet words.
  final List<Color> bands;
  final Color quiet;
  _OnSkyPalette._(this.c, this.bands, this.quiet) : super(c.dark);
  factory _OnSkyPalette(SkyTheme c) {
    final b = DaysOnSky.bands(c);
    return _OnSkyPalette._(c, b, DaysOnSky.quiet(c, b));
  }
  bool get season => c.paper;
  @override
  Color get bg => const Color(0x00000000);
  // what a card comes to, for the few things that mix their own colour with it
  @override
  Color get card => c.dark ? const Color(0x17FFFFFF) : const Color(0xD1FFFFFF);
  @override
  Color get label => c.ink;
  @override
  Color get label2 => quiet;
  @override
  Color get label3 => quiet.withValues(alpha: quiet.a * .62);
  @override
  Color get fill => c.ink.withValues(alpha: c.dark ? .14 : .07);
  @override
  Color get fill2 => c.ink.withValues(alpha: c.dark ? .10 : .05);
  @override
  Color get separator => c.ink.withValues(alpha: c.dark ? .16 : .12);
  @override
  Color get tint => c.ink;
  @override
  Color get onTint => c.onInk;
  @override
  Color get link => c.ink;
  @override
  bool operator ==(Object other) => other is _OnSkyPalette && identical(other.c, c);
  @override
  int get hashCode => identityHashCode(c);
}

/// A card of 轻伴's Days. On the sky it is Today's own: the same lift of white, its shadow outside it and the light on
/// its upper edge ([QbLift]); elsewhere the plain card it was.
Widget _cnCard(BuildContext context, Palette pal, {Key? key, EdgeInsets? padding, Gradient? gradient, Color? edge, Clip clip = Clip.antiAlias, required Widget child}) {
  if (pal is _OnSkyPalette) {
    return QbLift(
      c: pal.c,
      kind: QbLiftKind.card,
      radius: DaysOnSky.radius,
      // Today's glass (0.336.0), without its blur: nothing but the sky is behind a card here
      glass: QbGlass.days && QbGlass.at(pal.c),
      child: Container(
        key: key,
        padding: padding,
        clipBehavior: clip,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(DaysOnSky.radius), gradient: QbLight.card(pal.c, glass: QbGlass.days && QbGlass.at(pal.c)).gradient),
        child: child,
      ),
    );
  }
  return Container(
    key: key,
    padding: padding,
    clipBehavior: clip,
    decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(20), border: edge == null ? null : Border.all(color: edge), gradient: gradient),
    child: child,
  );
}

class _CnInk {
  final Palette pal;
  const _CnInk(this.pal);

  /// The page wears 节后轻断季: its paper under the page, or the plain one with Increase Contrast.
  bool get season => pal is _SeasonPalette || (pal is _OnSkyPalette && (pal as _OnSkyPalette).season);

  /// The page stands on Today's sky.
  bool get sky => pal is _OnSkyPalette;
  Color get ink => pal.label;
  Color get onInk => season ? DaysSeason.dotOn(pal.dark) : (pal is _OnSkyPalette ? (pal as _OnSkyPalette).c.onInk : (pal.dark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF)));

  /// The ink of the pictures and of the calendar's dots: on the sky the page's one ink (墨 on the season's paper),
  /// elsewhere the words' own.
  Color get pic => sky ? (season ? DaysSeason.dot(pal.dark) : DaysOnSky.ink(pal.dark)) : ink;
  Color get soft => pal.label3.withValues(alpha: pal.dark ? .5 : .38);
  Color get warm => FuelColors(pal.dark).fat;
  Color get warmInk => FuelColors(pal.dark).fatInk;
  Color get seal => season && pal.dark ? SpringColors.nightSeal : (pal.dark ? const Color(0xFFFF7A6E) : const Color(0xFFB7312C));

  /// The seal's red for small words: on the season's ink night a lighter one, so that they read. On the sky such a
  /// word is bold in the sky's ink: red does not read on every sky, and the page keeps its colours few.
  Color get word => sky && !season ? pal.label : (season && pal.dark ? SpringColors.nightWord : seal);
}

/// The four tiles wear four colours of Today's sky, far apart, so each number can be told from the next at a glance
/// (0.318.0; Tengbo, 2026-12-26, with 0.317.0 on his phone: "它看着太紧凑了，太满了 … 就是黑白两道，但是很难去区分 … 不要做的就是
/// 一个颜色放在一块", then "我们要不要试一下 用 那个天空的颜色变化", and from real pages picked "天色，拉开的这一版"): this week midday's
/// blue, fat burning the golden hour's orange, the average dusk's violet, her weight dusk's rose (the stops of
/// `SkyTheme.real` in `lib/ui/sky.dart`). Each lies on the card as a wash that grows towards the tile's foot, and the
/// tile's own picture has its colour; the numbers stay ink. Not in 节后轻断季 (the season's round comes later) and not
/// with Increase Contrast, where the tiles are as they were.
///
/// Since 0.320.0 the page is one tone, "雾色" (Tengbo, 2026-12-26, of the black dots under four bright tiles: "日历上的
/// 这个圆圈圈好像是应该要自己的一个颜色 … 颜色不要太突出 … 这一个页面上面颜色要保持一致，或者是你可以不一样，但是你必须要相辅相成 … 一定要有高级感
/// … 不能杂不能乱", and "也不需要去考虑说什么一定要是天空的颜色"; from three whole pages he picked "丙 雾色一套" over the dots alone in a
/// night blue or a pale blue): the four keep their hues, blue, apricot, violet and rose, greyed and brought to one
/// depth, and the calendar's dots are a grey blue of the same family in place of black (white, on a dark phone). The
/// one bright colour left on the page is the body's orange on fat burning.
class DaysSky {
  /// Off: white tiles with ink pictures and the warm corner on fat burning, as in 0.317.
  static const on = true;

  /// How much of the sky's colour lies on the card, at the tile's top and at its foot.
  static const top = .10, foot = .32, topDark = .16, footDark = .40;

  static bool at(BuildContext c, {required bool season}) => on && !DaysOnSky.on && !season && !MediaQuery.highContrastOf(c);

  /// The colour a tile wears: its hue of the sky, greyed, all four at one depth.
  static Color sky(String id, bool dark) => switch (id) {
        'week' => dark ? const Color(0xFF7391B0) : const Color(0xFF8DABC9), // 雾蓝, from midday's blue
        'burn' => dark ? const Color(0xFFB58A62) : const Color(0xFFDDB38B), // 杏, from the golden hour
        'avg' => dark ? const Color(0xFF8C80AA) : const Color(0xFFA398BF), // 藕紫, from dusk's violet
        _ => dark ? const Color(0xFFAC7D8B) : const Color(0xFFCF9EAA), // 豆沙, from dusk's rose
      };

  /// The colour of the tile's own picture: its hue, deep enough to be seen on the wash. Fat burning keeps the body's
  /// orange and the needle the ruler's seal red.
  static Color hue(String id, bool dark, Color warm, Color seal) => switch (id) {
        'week' => dark ? const Color(0xFF9DBBD8) : const Color(0xFF4E7AA6),
        'burn' => warm,
        'avg' => dark ? const Color(0xFFB7ACD6) : const Color(0xFF75689F),
        _ => seal,
      };

  /// A day of the calendar that had a fast: a grey blue of the tiles' family in place of black, and of white on a
  /// dark phone, where a month of white dots glared.
  static Color dot(bool dark) => dark ? const Color(0xFF5C6C90) : const Color(0xFF3F4D6C);

  /// The number on such a dot.
  static const dotOn = Color(0xFFFFFFFF);

  /// The pale ground of a day that ended early, under the part that is filled.
  static Color dotSoft(bool dark) => dot(dark).withValues(alpha: dark ? .22 : .12);

  /// The tile's ground, from its top to its foot.
  static List<Color> ground(String id, bool dark, Color card) =>
      [for (final a in dark ? const [topDark, footDark] : const [top, foot]) Color.alphaBlend(sky(id, dark).withValues(alpha: a), card)];
}

/// The phone's colours on a tile that wears a sky: the small words a step stronger, so they read on its foot too.
class _SkyPalette extends Palette {
  const _SkyPalette(super.dark);
  @override
  Color get label2 => dark ? const Color(0xD9EBEBF5) : const Color(0xD93C3C43);
}

/// The phone's colours with ink in the yellow's place (the month picker of 轻伴's Days).
class _InkPalette extends Palette {
  const _InkPalette(super.dark);
  @override
  Color get tint => label;
  @override
  Color get onTint => dark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
  @override
  Color get link => label;
}

const _wdZh = ['一', '二', '三', '四', '五', '六', '日'];
const _wdEn = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

String _unitTxt(String u, bool zh) => u == 'jin' ? '斤' : (u == 'lb' ? (zh ? '磅' : 'lb') : (zh ? '公斤' : 'kg'));

/// The unit she reads her weight in (the one of About you, or the edition's first).
String daysUnit(Store s, bool zh) {
  final us = weightUnits(zh), u = s.body?['unit'];
  return us.contains(u) ? u as String : us.first;
}

/// "晚上好，小满" by the phone's clock, with her name when Me has one.
String daysHello(int hour, String? name, bool zh) {
  final w = hour < 5
      ? (zh ? '夜深了' : 'It’s late')
      : hour < 11
          ? (zh ? '早上好' : 'Good morning')
          : hour < 13
              ? (zh ? '中午好' : 'Good day')
              : hour < 18
                  ? (zh ? '下午好' : 'Good afternoon')
                  : (zh ? '晚上好' : 'Good evening');
  final n = name?.trim() ?? '';
  return n.isEmpty ? w : (zh ? '$w，$n' : '$w, $n');
}

// ---------- a day as a dot ----------

/// A day of the calendar as a dot: full ink (the page's grey blue since 0.320.0, `DaysSky.dot`) for a goal reached, filled from below as far as an early day got (never
/// red, never a mark), a dashed ring for a cheat day, a dotted one for time off, and only its number for a day
/// without a fast. Today has a warm ring, the chosen day an ink one outside it.
class DayDot extends CustomPainter {
  final String st;
  final double part;
  final String text;
  final bool today, sel, ahead;
  final Color ink, onInk, soft, warm, dim;

  /// The number of a day without a fast, and the upper part of an early day's number, where they are not the dot's
  /// own colour (the calendar since 0.320.0: the page's ink, and white on a dark phone).
  final Color? plain, over;

  /// How far the dot stands in from the box, for the rings (the small dots of a tile and the legend have none).
  final double pad;
  const DayDot(this.st, {this.part = 0, this.text = '', this.today = false, this.sel = false, this.ahead = false, required this.ink, required this.onInk, required this.soft, required this.warm, required this.dim, this.plain, this.over, this.pad = 6});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2 - pad;
    final full = st == 'done', early = st == 'early';
    if (full) {
      canvas.drawCircle(c, r, Paint()..color = ink);
    } else if (early) {
      canvas.drawCircle(c, r, Paint()..color = soft);
      canvas.save();
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
      canvas.drawRect(Rect.fromLTRB(c.dx - r, c.dy + r - 2 * r * part, c.dx + r, c.dy + r), Paint()..color = ink);
      canvas.restore();
    } else if (st == 'flex' || st == 'off') {
      final dots = st == 'off', n = dots ? (r > 8 ? 16 : 8) : (r > 8 ? 12 : 6);
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..color = dim;
      for (var i = 0; i < n; i++) {
        canvas.drawArc(Rect.fromCircle(center: c, radius: r - .75), i * 2 * math.pi / n, dots ? .001 : math.pi / n, false, p);
      }
    } else if (text.isEmpty) {
      // a small dot with nothing in it: a fine ring, fainter for a day still ahead
      canvas.drawCircle(
          c,
          r - .75,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = ahead ? soft.withValues(alpha: soft.a * .6) : soft);
    }
    if (today) {
      canvas.drawCircle(
          c,
          r + 2,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = warm);
    }
    if (sel) {
      canvas.drawCircle(
          c,
          r + 4,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = ink);
    }
    if (text.isEmpty) return;
    TextPainter tp(Color col) => TextPainter(
          text: TextSpan(
              text: text,
              style: TextStyle(fontFamily: kFont, fontSize: 15, height: 1.2, fontWeight: full || early ? FontWeight.w600 : FontWeight.w500, color: col, fontFeatures: const [FontFeature.tabularFigures()])),
          textDirection: TextDirection.ltr,
        )..layout();
    final a = tp(full ? onInk : (early ? (over ?? ink) : (ahead ? dim : (plain ?? ink))));
    final at = c - Offset(a.width / 2, a.height / 2);
    a.paint(canvas, at);
    a.dispose();
    if (early) {
      // the part of the number that stands in the ink is drawn in the ink's own light
      final b = tp(onInk);
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(c.dx - r, c.dy + r - 2 * r * part, c.dx + r, c.dy + r));
      b.paint(canvas, at);
      canvas.restore();
      b.dispose();
    }
  }

  @override
  bool shouldRepaint(DayDot o) =>
      o.st != st || o.part != part || o.text != text || o.today != today || o.sel != sel || o.ahead != ahead || o.ink != ink || o.onInk != onInk || o.soft != soft || o.warm != warm || o.dim != dim || o.plain != plain || o.over != over;
}

// ---------- bars ----------

/// A few bars with a number over each and a word under it (a tile opened); without words, the small ones on a
/// tile's face. They grow from the foot as [grow] goes to 1.
class _Bars extends CustomPainter {
  final List<double> v;
  final List<String> over, under;
  final List<bool> faint;
  final int? bold;
  final Color bar, low, text, text2;
  final double grow;
  final bool mini;
  const _Bars(this.v, {this.over = const [], this.under = const [], this.faint = const [], this.bold, required this.bar, required this.low, required this.text, required this.text2, this.grow = 1, this.mini = false});

  @override
  void paint(Canvas canvas, Size size) {
    final n = v.length;
    if (n == 0) return;
    var top = 0.0;
    for (final x in v) {
      top = math.max(top, x);
    }
    final t0 = mini ? 0.0 : 18.0, b0 = mini ? 0.0 : 20.0, h = size.height - t0 - b0;
    final col = size.width / n, bw = mini ? math.min(col * .56, 10.0) : math.min(col * .5, 26.0), rr = Radius.circular(mini ? 2.5 : 5);
    void word(String s, double x, double y, Color c, {bool on = false}) {
      if (s.isEmpty) return;
      final tp = TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontFamily: kFont, fontSize: 11, height: 1.2, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: c, fontFeatures: const [FontFeature.tabularFigures()])),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, y));
      tp.dispose();
    }

    for (var i = 0; i < n; i++) {
      final x = col * (i + .5), full = top <= 0 ? 0.0 : v[i] / top * h, bh = v[i] <= 0 ? 0.0 : math.max(full * grow, mini ? 3.0 : 4.0);
      final soft = i < faint.length && faint[i];
      // a day or a week with nothing: a short mark on the floor, so the row still reads as a row
      final r = v[i] <= 0 ? Rect.fromLTWH(x - bw / 2, t0 + h - 2, bw, 2) : Rect.fromLTWH(x - bw / 2, t0 + h - bh, bw, bh);
      canvas.drawRRect(RRect.fromRectAndRadius(r, v[i] <= 0 ? const Radius.circular(1) : rr), Paint()..color = v[i] <= 0 || soft ? low : bar);
      if (mini) continue;
      if (i < over.length && v[i] > 0) word(over[i], x, t0 + h - bh - 16, text, on: i == bold);
      if (i < under.length) word(under[i], x, t0 + h + 6, i == bold ? text : text2, on: i == bold);
    }
  }

  @override
  bool shouldRepaint(_Bars o) => true;
}

// ---------- the week's fat burning as hills ----------

/// Fat burning as seven warm hills, a day each (0.323.0; Tengbo, 2026-12-27, a few hours after the ring of 0.322.0: "我觉得要
/// 不换成暖丘吧", and from three real pages picked "上次那版暖丘", the seven that stand apart, over one ridge and over the ring).
/// A hill is as high as the hours over it, 8 twice as high as 4 ([burnShares]; 0.323.1, Tengbo the same day, with 4, 6
/// and 8 equally high on his phone because all had reached their goals: "为什么这几个都看着是一样高低"). The hours are counted only
/// to her own goal, so a fast that ran on has no higher hill. A fast that ended early is a lower hill in the same
/// orange, a day without fat burning a small dot on the ground.
///
/// Small on the tile's face ([mini]); opened, the hours stand over each hill and the day under it.
class BurnHills extends CustomPainter {
  final List<double> share, h;
  final List<String> under;
  final int bold;
  final Color warm, text, text2;
  final bool mini, strong;
  const BurnHills(this.share, this.h, {this.under = const [], this.bold = -1, required this.warm, required this.text, required this.text2, this.mini = false, this.strong = false});

  static const height = 150.0;

  /// The room over the hills for the hours, and under them for the days.
  double get head => mini ? 1 : 20;
  double get foot => mini ? 0 : 20;

  /// Where hill [i] has its top.
  Offset top(int i, Size size) {
    final base = size.height - foot;
    return Offset(size.width / 7 * (i + .5), base - share[i].clamp(0.0, 1.0) * (base - head));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final base = size.height - foot, col = size.width / 7;
    final fill = Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [warm.withValues(alpha: strong ? 1 : .92), warm.withValues(alpha: strong ? .45 : .16)]).createShader(Rect.fromLTRB(0, head, size.width, base));
    void word(String s, double x, double y, Color c, {bool on = false}) {
      final tp = TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontFamily: kFont, fontSize: 11, height: 1.2, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: c, fontFeatures: const [FontFeature.tabularFigures()])),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, y));
      tp.dispose();
    }

    for (var i = 0; i < 7; i++) {
      final o = top(i, size);
      if (h[i] <= 0) {
        canvas.drawCircle(Offset(o.dx, base - (mini ? 1.5 : 2)), mini ? 1.2 : 2, Paint()..color = text2.withValues(alpha: strong ? .8 : .4));
      } else {
        // its feet reach the middle of the days beside it, so the week is one soft row
        canvas.drawPath(
            Path()
              ..moveTo(o.dx - col, base)
              ..cubicTo(o.dx - col * .42, base, o.dx - col * .40, o.dy, o.dx, o.dy)
              ..cubicTo(o.dx + col * .40, o.dy, o.dx + col * .42, base, o.dx + col, base)
              ..close(),
            fill);
      }
      if (mini) continue;
      if (h[i] > 0) word(numTxt(h[i]).replaceAll(RegExp(r'\.0$'), ''), o.dx, o.dy - 16, text, on: i == bold);
      word(under[i], o.dx, base + 6, i == bold ? text : text2, on: i == bold);
    }
  }

  @override
  bool shouldRepaint(BurnHills o) => true;
}

/// Clips only the foot of a tile's small picture as it gives way: the first and the last hill reach a little past it,
/// into the tile's own margin.
class _FootClip extends CustomClipper<Rect> {
  const _FootClip();
  @override
  Rect getClip(Size size) => Rect.fromLTRB(-14, 0, size.width + 14, size.height);
  @override
  bool shouldReclip(_FootClip o) => false;
}

// ---------- the top of the page ----------

/// A Ramadan fast, or a sunset fast after it (Bluemoon): counted apart from the everyday ones.
bool _sacred(Fast f) => f.plan == 'ramadan' || f.plan == 'sunna';

/// The 农历 date of a day, in 轻伴 only: Bluemoon's calendar has none, in 中文 too.
LunarDay? _lunar(String day) => isChina ? lunarOf(day) : null;

/// "晚上好，小满" over the day, with her picture.
class _CnHello extends StatelessWidget {
  final Store s;
  const _CnHello(this.s);
  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), now = _now(), d = Now.dt();
    final t = totals(everyday(s.fasts)), lu = _lunar(dayKey(now)), a = s.cloud.auth;
    // counted from the day of her first fast (the app keeps no other first day)
    final n = t.n == 0 ? 0 : DateTime(d.year, d.month, d.day).difference(keyToDate(dayKey(t.since))).inDays + 1;
    // in 节后轻断季 the small line says the season once, in the words Today's red envelope has (0.324.0)
    final sd = DaysSeason.at(s, now) ? s.springDay(now) : null, spring = sd == null ? null : '节后轻断 · 第 $sd 天';
    final sub = [
      if (spring != null) spring else if (n > 0) zh ? '和轻伴的第 $n 天' : 'Day $n with Bluemoon',
      if (zh && lu != null) n > 0 || spring != null ? lu.name : '农历${lu.name}',
      // Bluemoon has no 农历: the short date beside the day (it fits a narrow phone), the long one alone before a first fast
      if (!zh || lu == null) n > 0 ? _mdShort(dayKey(now), zh) : dayLong(dayKey(now), zh),
    ].join(' · ');
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 16, DaysOnSky.lay(s, now) && t.n > 0 ? 8 : 18),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(daysHello(d.hour, s.name, zh), key: const ValueKey('daysHello'), maxLines: 1, style: TextStyle(fontSize: 28, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.3, color: pal.label)),
            ),
            const SizedBox(height: 3),
            () {
              final st = TextStyle(fontSize: 15, height: 1.3, color: pal.label2, fontFeatures: const [FontFeature.tabularFigures()]);
              if (spring == null) return Text(sub, key: const ValueKey('daysHelloSub'), maxLines: 1, overflow: TextOverflow.ellipsis, style: st);
              return Text.rich(
                TextSpan(children: [TextSpan(text: spring, style: TextStyle(fontWeight: FontWeight.w600, color: _CnInk(pal).word)), TextSpan(text: sub.substring(spring.length))]),
                key: const ValueKey('daysHelloSub'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: st,
              );
            }(),
          ]),
        ),
        const SizedBox(width: 12),
        ExcludeSemantics(child: AvatarView(avatarNow(s), key: const ValueKey('daysAvatar'), size: 44, fallback: a == null ? '' : avatarDefault(a.uid.isNotEmpty ? a.uid : a.email), photo: a?.photo)),
      ]),
    );
  }
}

/// The total and the count, side by side, each with its own label (Tengbo, 2026-12-26: "那这个累计断食的小时 还有就是
/// 断食总共的次数呢"). They are not tiles: there is nothing more to open.
///
/// Since 0.332.0 they are the page's one large thing, written on the page itself with no card round them (Tengbo,
/// 2026-12-28: "累计断食时常 应该有一个自己的位置 … 还有总次数 我觉得也很重要", picked "丙二 累计直接站在天上"), and 「自 … 起」 is
/// not said: the greeting's 「和轻伴的第 N 天」 says it. In 节后轻断季 the same, in Song (0.335.0).
class _CnSum extends StatelessWidget {
  /// The size of the two numbers on the page itself.
  static const hero = 58.0;

  final Store s;
  final int play;
  const _CnSum(this.s, this.play);
  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context);
    final t = totals(everyday(s.fasts)), since = DateTime.fromMillisecondsSinceEpoch(t.since);
    // the name of each number is bold and in full ink, so it reads as that number's title (0.319.0)
    final cap = TextStyle(fontSize: 14, height: 1.3, fontWeight: FontWeight.w600, color: pal.label);
    final season = _CnInk(pal).season, lay = DaysOnSky.lay(s, _now());
    final big = lay
        ? TextStyle(fontFamily: season ? DaysSeason.song : null, fontSize: hero, height: 1.08, fontWeight: FontWeight.w700, letterSpacing: season ? 0 : -hero * .025, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()])
        : TextStyle(fontFamily: season ? DaysSeason.song : null, fontSize: 34, height: 1.1, fontWeight: FontWeight.w700, letterSpacing: season ? 0 : -.6, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]);
    final unit = TextStyle(fontSize: lay ? 17 : 15, height: 1.2, fontWeight: FontWeight.w500, color: pal.label2);
    Widget cell(String key, String label, Widget num, String u, String? foot) => Semantics(
          key: ValueKey(key),
          container: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(label, maxLines: 1, style: cap),
            SizedBox(height: lay ? 0 : 4),
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.bottomLeft, child: num)),
              const SizedBox(width: 5),
              Text(u, style: unit),
            ]),
            if (foot != null) ...[const SizedBox(height: 4), Text(foot, key: const ValueKey('totSince'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.3, color: pal.label2))],
          ]),
        );
    if (lay) {
      // The count stands over the right one of the two tiles under it, as far in from its edge as the total is from the
      // left one's (0.333.1; Tengbo, 2026-12-28: "是不是贴太近了？"). A total too wide for its half pushes the count on, and
      // where both no longer fit they shrink together, so the two numbers are always one size.
      const inset = 4.0;
      return Padding(
        key: const ValueKey('daysTotals'),
        padding: const EdgeInsets.fromLTRB(16 + inset, 16, 16 + inset, 22),
        child: LayoutBuilder(
          builder: (_, c) => Align(
            alignment: Alignment.topLeft,
            heightFactor: 1,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topLeft,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                ConstrainedBox(
                  constraints: BoxConstraints(minWidth: c.maxWidth / 2 + _CnTiles.gap / 2 + inset),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 20),
                    child: cell('stHours', zh ? '累计断食' : 'Total fasted', Roll(key: const ValueKey('totN'), text: numTxt(t.hours), play: play, style: big), zh ? '小时' : 'hours', !isChina && s.fasts.any(_sacred) ? (zh ? '日常断食' : 'everyday fasts') : null),
                  ),
                ),
                cell('stFasts', zh ? '断食次数' : 'Fasts', Text('${t.n}', style: big), zh ? '次' : '', null),
              ]),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        key: const ValueKey('daysTotals'),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(20), border: season ? Border.all(color: DaysSeason.hair(pal.dark)) : null),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              flex: 3,
              child: cell('stHours', zh ? '累计断食' : 'Total fasted', Roll(key: const ValueKey('totN'), text: numTxt(t.hours), play: play, style: big), zh ? '小时' : 'hours',
                  zh ? '自 ${since.year} 年 ${since.month} 月 ${since.day} 日起' : 'Since ${_mdShort(dayKey(t.since), false)}, ${since.year}'),
            ),
            Container(width: .5, margin: const EdgeInsets.symmetric(horizontal: 14), color: pal.separator),
            Expanded(flex: 2, child: cell('stFasts', zh ? '断食次数' : 'Fasts', Text('${t.n}', style: big), zh ? '次' : '', null)),
          ]),
        ),
      ),
    );
  }
}

// ---------- the tiles ----------

/// The four tiles: this week, fat burning, the average, her weight. A tap opens one where it stands, as wide as the
/// page, and the others close ranks ([TileGrid]); a tap on its head closes it again.
///
/// Since 0.332.0 ([DaysOnSky]) there are three and 这一周 is not one of them (Tengbo, 2026-12-28: "就这一周 就是这个数据 可以不要
/// 因为它给的作用真的不多"): fat burning and the average side by side, and her weight a row as wide as the page, the scale
/// beside the words; the average is such a row too where there is no fat burning. 节后轻断季 keeps its four.
class _CnTiles extends StatefulWidget {
  /// The room between two tiles.
  static const gap = 10.0;

  final Store s;

  /// Counts each time Days opens: the bars grow and the needle swings once.
  final int play;

  /// A tile has opened: bring it over the tab bar.
  final void Function(BuildContext tile) onOpened;
  const _CnTiles({super.key, required this.s, required this.play, required this.onOpened});
  @override
  State<_CnTiles> createState() => _CnTilesState();
}

class _CnTilesState extends State<_CnTiles> with TickerProviderStateMixin {
  Store get s => widget.s;
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 460), value: 1);
  late final AnimationController _grow = AnimationController(vsync: this, duration: const Duration(milliseconds: 700), value: 1);
  String? _open, _was;
  final _keys = {for (final id in const ['week', 'burn', 'avg', 'weight']) id: GlobalKey()};

  // her weight
  int _swing = 0;
  bool _entry = false;
  int _val = 0;

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void initState() {
    super.initState();
    _swing = widget.play;
    _c.addStatusListener((st) {
      if (st != AnimationStatus.completed || !mounted) return;
      setState(() => _was = null);
      final cx = _open == null ? null : _keys[_open]!.currentContext;
      if (cx != null) widget.onOpened(cx);
    });
  }

  @override
  void didUpdateWidget(_CnTiles old) {
    super.didUpdateWidget(old);
    if (widget.play != old.play) {
      // Days opened again: the tiles are closed, the bars grow and the scale reads her once more
      _open = null;
      _was = null;
      _entry = false;
      _c.value = 1;
      _swing++;
      if (!_still) _grow.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _grow.dispose();
    super.dispose();
  }

  void _tap(String id) {
    Haptics.play('select');
    setState(() {
      _was = _open;
      _open = _open == id ? null : id;
      _entry = false;
      if (_open == 'weight') _swing++;
    });
    if (_still) {
      _c.value = 1;
      setState(() => _was = null);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final cx = _open == null ? null : _keys[_open]!.currentContext;
        if (cx != null && mounted) widget.onOpened(cx);
      });
    } else {
      _c.forward(from: 0);
      if (_open != null && _open != 'weight') _grow.forward(from: 0);
    }
  }

  /// The tiles this person has, in their order.
  List<String> get ids {
    final fin = finished(everyday(s.fasts));
    return [
      if (fin.isNotEmpty && !DaysOnSky.lay(s, _now())) 'week',
      // fat burning: never in Care mode, and only where a flame can light (a plan over 12 hours, or a fast that got there)
      if (fin.isNotEmpty && !s.care && (s.plan.fast > flameFromH || burnTotal(s.fasts) > 0)) 'burn',
      if (fin.isNotEmpty) 'avg',
      // her weight: only if she gave one, and never in Care mode, which keeps none
      if (!s.care && s.weights.isNotEmpty) 'weight',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), ink = _CnInk(pal), list = ids;
    if (list.isEmpty) return const SizedBox.shrink();
    if (_open != null && !list.contains(_open)) _open = null;
    if (_was != null && !list.contains(_was)) _was = null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: AnimatedBuilder(
        animation: Listenable.merge([_c, _grow]),
        builder: (context, _) {
          final t = _page.transform(_c.value), g = _spr.transform(_grow.value);
          int? at(String? id) => id == null ? null : list.indexOf(id);
          return TileGrid(
            key: const ValueKey('daysTiles'),
            from: at(_was),
            to: at(_open),
            t: t,
            wide: {for (final id in list) if (_row(id, list)) list.indexOf(id)},
            children: [
              for (final id in list)
                _tile(id, pal, ink, zh, id == _open ? t : (id == _was ? 1 - t : 0.0), g),
            ],
          );
        },
      ),
    );
  }

  /// A tile that is a row of the page: her weight, and the average where it has no fat burning beside it (0.332.0).
  bool _row(String id, List<String> list) => DaysOnSky.lay(s, _now()) && (id == 'weight' || (id == 'avg' && !list.contains('burn')));

  Widget _tile(String id, Palette pal, _CnInk ink, bool zh, double o, double g) {
    final now = _now(), lay = DaysOnSky.lay(s, now), row = _row(id, ids);
    // each tile in its own colour of the sky (not in the season, not with Increase Contrast)
    final sky = DaysSky.at(context, season: s.springLook(now));
    final season = ink.season;
    if (sky) pal = _SkyPalette(pal.dark);
    final hue = sky ? DaysSky.hue(id, pal.dark, ink.warm, ink.seal) : (id == 'burn' ? ink.warm : ink.pic);
    final wash = sky ? DaysSky.ground(id, pal.dark, pal.card) : null;
    // the tile's name is bold and in full ink (0.319.0; Tengbo: "数据的名称有一点点的淡化 … 加成粗体，就是更加明显一点")
    final cap = TextStyle(fontSize: 14, height: 1.3, fontWeight: FontWeight.w600, color: pal.label);
    // under the page's two large numbers a tile's own is a size smaller and a weight lighter
    final big = TextStyle(fontFamily: season ? DaysSeason.song : null, fontSize: lay ? 24 : 28, height: 1.15, fontWeight: lay ? FontWeight.w600 : FontWeight.w700, letterSpacing: season ? 0 : -.4, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]);
    final unit = TextStyle(fontSize: 14, height: 1.2, fontWeight: FontWeight.w500, color: pal.label2);
    final note = TextStyle(fontSize: 13, height: 1.45, color: pal.label2);
    late final String label, value, u, say;
    late final Widget mini;
    Widget Function()? more;
    Color? glow;
    const miniH = 34.0, rowH = 40.0;
    switch (id) {
      case 'week':
        final w = weekOf(s.fasts, s.care ? const [] : s.flex.used, s.care ? const [] : s.freeKeys(now), now), n = w.where((d) => d.st == 'done' || d.st == 'early').length;
        final fm = fastDays(everyday(s.fasts));
        var h = 0.0;
        for (final d in w) {
          h += d.h;
        }
        label = zh ? '这一周' : 'This week';
        value = '$n';
        u = zh ? '/ 7 天' : 'of 7 days';
        say = zh ? '这一周，7 天里断食了 $n 天' : 'This week, $n of 7 days fasted';
        // seven dots of 16 points, smaller where the tile is too narrow for them (a phone 320 points wide)
        mini = LayoutBuilder(builder: (c, box) {
          final dm = math.min(16.0, (box.maxWidth - 12) / 7);
          return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (final d in w)
              SizedBox.square(
                dimension: dm,
                child: CustomPaint(painter: DayDot(d.st, part: dayPart(fm[d.key]), ahead: d.ahead, ink: hue, onInk: ink.onInk, soft: ink.soft, warm: ink.warm, dim: pal.label2, pad: .5)),
              ),
          ]);
        });
        more = () {
          final today = w.indexWhere((d) => d.key == dayKey(now));
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              height: 150,
              child: CustomPaint(
                painter: _Bars([for (final d in w) d.h],
                    over: [for (final d in w) numTxt(d.h)], under: zh ? _wdZh : _wdEn, faint: [for (final d in w) d.st == 'early'], bold: today, bar: hue, low: ink.soft, text: pal.label, text2: pal.label2, grow: g),
              ),
            ),
            const SizedBox(height: 10),
            Text(h > 0 ? (zh ? '这一周一共断食 ${numTxt(h)} 小时。' : '${numTxt(h)} hours fasted this week.') : (zh ? '这一周还没有断食。' : 'No fast yet this week.'), key: const ValueKey('weekSay'), style: note),
          ]);
        };
      case 'burn':
        final w = weekOf(s.fasts, const [], const [], now), d = Now.dt();
        final all = burnTotal(s.fasts), month = burnTotal(s.fasts, from: DateTime(d.year, d.month).millisecondsSinceEpoch);
        var wk = 0.0;
        for (final x in w) {
          wk += x.burn;
        }
        label = zh ? '燃脂时长' : 'Fat burning';
        value = numTxt(all);
        u = zh ? '小时' : 'hours';
        say = zh ? '燃脂时长，一共 ${numTxt(all)} 小时' : 'Fat burning, ${numTxt(all)} hours in all';
        if (!sky && !ink.sky) glow = ink.warm;
        final strong = MediaQuery.highContrastOf(context), today = w.indexWhere((x) => x.key == dayKey(now)), up = burnShares(w);
        BurnHills hills(bool small) => BurnHills([for (final x in up) x * g.clamp(0.0, 1.0)], [for (final x in w) x.burn],
            under: zh ? _wdZh : _wdEn, bold: today, warm: hue, text: pal.label, text2: pal.label2, mini: small, strong: strong);
        mini = CustomPaint(key: const ValueKey('burnMini'), size: Size.infinite, painter: hills(true));
        more = () {
          Widget cell(String key, String l, double v) => Expanded(
                child: Column(key: ValueKey(key), crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l, style: cap),
                  const SizedBox(height: 2),
                  Text.rich(TextSpan(text: numTxt(v), children: [TextSpan(text: zh ? ' 小时' : ' h', style: unit)]), style: big.copyWith(fontSize: 22)),
                ]),
              );
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              height: BurnHills.height,
              child: Semantics(
                label: [for (var i = 0; i < 7; i++) if (w[i].burn > 0) zh ? '周${_wdZh[i]} ${numTxt(w[i].burn)} 小时' : '${dayLong(w[i].key, zh)}: ${numTxt(w[i].burn)} h'].join(zh ? '，' : ', '),
                child: CustomPaint(
                  key: const ValueKey('burnHills'),
                  painter: hills(false),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(children: [cell('burnWeek', zh ? '这一周' : 'This week', wk), const SizedBox(width: 12), cell('burnMonth', zh ? '这个月' : 'This month', month)]),
            const SizedBox(height: 12),
            Text(zh ? '从每次断食的第 12 小时算起，只算到你自己的目标为止。' : 'Counted from the 12th hour of each fast, and only as far as your own goal.', key: const ValueKey('burnSay'), style: note),
          ]);
        };
      case 'avg':
        final t = totals(everyday(s.fasts)), wk = weeksBack(s.fasts, now);
        label = zh ? '平均时长' : 'Average fast';
        value = numTxt(t.avg);
        u = zh ? '小时' : 'hours';
        say = zh ? '平均每次断食 ${numTxt(t.avg)} 小时' : 'Average fast, ${numTxt(t.avg)} hours';
        mini = CustomPaint(size: Size.infinite, painter: _Bars([for (final x in wk) x.h], bar: hue, low: ink.soft, text: pal.label, text2: pal.label2, grow: g, mini: true));
        more = () => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                height: 150,
                child: CustomPaint(
                  painter: _Bars([for (final x in wk) x.h],
                      over: [for (final x in wk) numTxt(x.h)],
                      under: [for (final x in wk) zh ? '${keyToDate(x.s).month}/${keyToDate(x.s).day}' : _mdShort(x.s, false)],
                      bold: wk.length - 1,
                      bar: hue,
                      low: ink.soft,
                      text: pal.label,
                      text2: pal.label2,
                      grow: g),
                ),
              ),
              const SizedBox(height: 10),
              Text(zh ? '每根是一周的平均时长，日期是那一周的周一。' : 'Each bar is a week’s average; the date is that week’s Monday.', key: const ValueKey('avgSay'), style: note),
            ]);
      default:
        final ws = s.weights, un = daysUnit(s, zh), kg = (s.body!['kg'] as num).toDouble(), goal = (s.body!['goal'] as num?)?.toDouble();
        double inU(double k) => kgTo(k, un);
        label = zh ? '体重' : 'Weight';
        // while she slides today's weight, the tile's own number is the one that changes: one number, said once
        value = _entry && id == _open ? (_val / 10).toStringAsFixed(1) : inU(kg).toStringAsFixed(1);
        u = _unitTxt(un, zh);
        say = zh ? '体重 $value $u' : 'Weight $value $u';
        ScaleDial dial(bool bigOne) => ScaleDial(
              key: ValueKey(bigOne ? 'scaleBig' : 'scaleMini'),
              value: inU(kg),
              start: inU(ws.first.kg),
              goal: goal == null ? null : inU(goal),
              marks: [for (final e in ws.skip(1)) inU(e.kg)],
              jin: un != 'kg',
              big: bigOne,
              play: _swing,
              ink: pal.label,
              mark: ink.seal,
              // the rings of where she began and her goal are cut out of the dial in the tile's own ground
              ground: pal is _OnSkyPalette ? Color.alphaBlend(pal.card, pal.c.bands[8]) : (wash == null ? pal.card : Color.lerp(wash[0], wash[1], .7)!),
              startWord: zh ? '起点' : 'Start',
              goalWord: zh ? '目标' : 'Goal',
              fontFamily: kFont,
            );
        mini = dial(false);
        more = () => _weightMore(pal, ink, zh, un, kg, ws, dial(true), note);
    }
    final chev = Transform.rotate(angle: math.pi * o, child: LineIcon('M1.5 3.75 6 8.25l4.5-4.5', size: 12, box: 12, stroke: 2, color: pal.label3));
    final face = Semantics(
      button: true,
      expanded: id == _open,
      label: say,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('tile-$id'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _tap(id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: row
              // a row of the page: the words on the left where an open tile has them, the small picture beside them
              // (it fades where it stands as the row opens), the arrow at the top right
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(label, maxLines: 1, style: cap),
                    const SizedBox(height: 6),
                    Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                      Text(value, key: ValueKey('tileNum-$id'), maxLines: 1, style: big),
                      const SizedBox(width: 5),
                      Text(u, maxLines: 1, style: unit),
                    ]),
                  ]),
                  const SizedBox(width: 20),
                  Expanded(child: Padding(padding: const EdgeInsets.only(top: 6), child: Opacity(opacity: (1 - o * 1.6).clamp(0.0, 1.0), child: SizedBox(height: rowH, child: ExcludeSemantics(child: mini))))),
                  const SizedBox(width: 12),
                  Padding(padding: const EdgeInsets.only(top: 3), child: chev),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: cap)),
              chev,
            ]),
            const SizedBox(height: 6),
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.bottomLeft, child: Text(value, key: ValueKey('tileNum-$id'), maxLines: 1, style: big))),
              const SizedBox(width: 5),
              Text(u, maxLines: 1, style: unit),
            ]),
            // the small picture gives way to the large one as the tile opens
            SizedBox(height: 12 * (1 - o)),
            ClipRect(clipper: const _FootClip(), child: Align(alignment: Alignment.topCenter, heightFactor: 1 - o, child: Opacity(opacity: (1 - o * 1.6).clamp(0.0, 1.0), child: SizedBox(height: miniH, child: ExcludeSemantics(child: mini))))),
          ]),
        ),
      ),
    );
    return _cnCard(
      context,
      pal,
      key: _keys[id],
      edge: season ? DaysSeason.hair(pal.dark) : null,
      // the tile's sky, growing towards its foot; without it fat burning's tile has the body's warmth in one corner
      gradient: wash != null
          ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: wash)
          : glow == null
              ? null
              : RadialGradient(center: const Alignment(1.1, -1.2), radius: 1.5, colors: [Color.alphaBlend(glow.withValues(alpha: pal.dark ? .22 : .16), pal.card), pal.card], stops: const [0, .62]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        face,
        if (o > 0)
          ClipRect(
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: o,
              child: Opacity(
                opacity: ((o - .25) / .75).clamp(0.0, 1.0),
                child: Padding(key: ValueKey('tileMore-$id'), padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), child: more()),
              ),
            ),
          ),
      ]),
    );
  }

  // ---------- her weight, opened: the scale, what she kept, and today's ----------
  Widget _weightMore(Palette pal, _CnInk ink, bool zh, String un, double kg, List<({int t, double kg, bool first})> ws, Widget dial, TextStyle note) {
    final r = {'kg': (300, 2500), 'lb': (700, 4200), 'jin': (700, 4200)}[un]!, cur = (kgTo(kg, un) * 10).round().clamp(r.$1, r.$2);
    Widget btn(String key, String txt, VoidCallback onTap, {bool solid = true}) => Pressable(
          key: ValueKey(key),
          scale: .97,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: solid ? ink.ink : const Color(0x00000000), borderRadius: BorderRadius.circular(999)),
            child: Text(txt, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: solid ? ink.onInk : pal.label2)),
          ),
        );
    if (_entry) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 8),
        // the arc of setup, sliding under its mark, a tenth at a step (the card is narrower than a page, so the arc
        // needs less room under it)
        ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: .7,
            child: Ruler(
              key: ValueKey('scaleRuler-$un'),
              shape: RulerShape.arcSlide,
              min: r.$1,
              max: r.$2,
              value: _val,
              major: 10,
              gap: 1.6,
              label: (v) => v % 10 == 0 ? '${v ~/ 10}' : null,
              ink: pal.label,
              ahead: pal.label3,
              mark: ink.seal,
              semanticLabel: zh ? '今天的体重' : 'Today’s weight',
              semanticValue: (v) => '${(v / 10).toStringAsFixed(1)} ${_unitTxt(un, zh)}',
              onChanged: (v) => setState(() => _val = v),
            ),
          ),
        ),
        const SizedBox(height: 10),
        btn('scaleSave', zh ? '完成' : 'Done', () {
          Haptics.play('select');
          s.logWeight(toKg(_val / 10, un), _now());
          setState(() {
            _entry = false;
            _swing++; // she has stepped on: the needle swings and rests on today's weight
          });
        }),
        btn('scaleCancel', zh ? '取消' : 'Cancel', () => setState(() => _entry = false), solid: false),
      ]);
    }
    final rows = ws.reversed.take(5).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ExcludeSemantics(child: dial),
      const SizedBox(height: 6),
      for (final e in rows)
        Padding(
          key: ValueKey('scaleRow-${e.t}'),
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(children: [
            Text(e.t <= 0 ? (zh ? '起点' : 'Start') : '${_mdShort(dayKey(e.t), zh)}${e.first ? (zh ? ' · 起点' : ' · start') : ''}', style: TextStyle(fontSize: 15, height: 1.3, color: pal.label2, fontFeatures: const [FontFeature.tabularFigures()])),
            const Spacer(),
            Text('${kgTo(e.kg, un).toStringAsFixed(1)} ${_unitTxt(un, zh)}', style: TextStyle(fontSize: 15, height: 1.3, fontWeight: FontWeight.w600, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()])),
          ]),
        ),
      const SizedBox(height: 8),
      btn('scaleAdd', zh ? '记下今天的' : 'Add today’s', () {
        Haptics.play('select');
        setState(() {
          _entry = true;
          _val = cur;
        });
      }),
      const SizedBox(height: 10),
      Text(zh ? '想记的时候再记，不用每天。只有你自己看得到。' : 'Add one when you like, not every day. Only you see it.', key: const ValueKey('scaleSay'), textAlign: TextAlign.center, style: note),
    ]);
  }
}

// ---------- the calendar on the page: the chosen day large, the month as dots, the day's fast as a line of time ----------

extension _DaysCnView on DaysState {
  /// 轻伴's new Days: every part of the page.
  Widget _buildCn(Palette pal, bool zh, MediaQueryData mq) {
    String l(String en, String z) => zh ? z : en;
    final first1 = finished(s.fasts).isEmpty;
    final page = SingleChildScrollView(
        key: const ValueKey('daysScroll'),
        controller: _scroll,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: EdgeInsets.fromLTRB(0, math.max(mq.padding.top + 10, 24), 0, 104 + mq.padding.bottom),
        child: DefaultTextStyle(
          style: TextStyle(fontFamily: kFont, fontSize: 17, color: pal.label, letterSpacing: -.2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _CnHello(s),
            // before a fast is finished (0.325.0): her first fast laid out ahead and a few things to look at now, in
            // place of the made-up week
            if (first1 && DaysFirst.on) _firstLook(pal, zh, l) else if (first1) _firstUse(pal, zh, l) else _CnSum(s, play),
            // Bluemoon's own, as on its page before: the last Ramadan's line and the six days of Shawwal
            if (!first1 && !s.care && _ramLine(zh) != null) _group(pal, _ramRow(pal, _ramLine(zh)!)),
            if (ShawwalCard.on(s, TodayScreen.clock())) ShawwalCard(s: s, now: TodayScreen.clock()),
            _CnTiles(key: const ValueKey('cnTiles'), s: s, play: play, onOpened: _showBox),
            // with `DaysSeason.on` off, 节后轻断季 keeps the calendar card of 0.316 with its lanterns
            if (_cnCal) _calCn(pal, zh, l, first1) else _calendar(pal, zh, l, first1),
            // Bluemoon's import (轻伴 has none)
            if (!first1 && s.impTipOn(_now())) _ImpTip(key: const ValueKey('impTip'), s: s),
          ]),
        ),
      );
    if (pal is! _OnSkyPalette) return ColoredBox(color: pal.bg, child: page);
    // on Today's sky (0.332.0): the sky stands still behind the page with Today's grain, and the status bar goes by
    // the sky as on Today, not by the phone's light or dark
    final c = pal.c;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        systemNavigationBarColor: const Color(0x00000000),
        systemNavigationBarContrastEnforced: false,
        statusBarIconBrightness: c.dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: c.dark ? Brightness.dark : Brightness.light,
        systemNavigationBarIconBrightness: c.dark ? Brightness.light : Brightness.dark,
      ),
      child: Stack(fit: StackFit.expand, children: [
        RepaintBoundary(
          // it fades as Today's sky does, over the minute at dawn and at dusk when the words change from white to dark too
          child: AnimatedContainer(
            key: const ValueKey('daysSky'),
            duration: const Duration(milliseconds: 1200),
            curve: Curves.ease,
            decoration: BoxDecoration(gradient: DaysOnSky.ground(pal.bands)),
            child: QbLight.grain && QbLight.on(context) ? CustomPaint(painter: QbGrainPainter(c, MediaQuery.devicePixelRatioOf(context))) : null,
          ),
        ),
        RepaintBoundary(child: page),
      ]),
    );
  }

  Widget _calCn(Palette pal, bool zh, String Function(String, String) l, bool first1) {
    final ink = _CnInk(pal), r = monthRange(), cur = calY * 12 + calM, canPrev = cur > r.$1, canNext = cur < r.$2, many = r.$1 < r.$2;
    // 节后轻断季 stands on the page as every day does (0.335.0); before, the month was a 黄历 card, its red head with the
    // month and the arrows (a seal line at night)
    final season = ink.season, card = season && !DaysOnSky.lay(s, _now()), sp = SpringDays(SpringColors(pal.dark), paper: true);
    final t = dayKey(_now()), k = selDay ?? t, d = keyToDate(k), lu = _lunar(k), ll = lu == null ? null : lunarLabel(k);
    Widget arrow(bool prev, bool on) => Semantics(
          button: true,
          enabled: on,
          label: prev ? l('Previous month', '上个月') : l('Next month', '下个月'),
          excludeSemantics: true,
          child: GestureDetector(
            key: ValueKey(prev ? 'calPrev' : 'calNext'),
            behavior: HitTestBehavior.opaque,
            onTap: on ? () => step(prev ? -1 : 1) : null,
            child: SizedBox.square(
              dimension: 44,
              child: Center(
                child: Opacity(
                  opacity: on ? 1 : .25,
                  child: LineIcon(prev ? 'M12.5 1.5 5.5 9l7 7.5' : 'M5.5 1.5 12.5 9l-7 7.5', size: 18, box: 18, stroke: 2, color: card ? sp.title : pal.label),
                ),
              ),
            ),
          ),
        );
    final month = Row(mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text(zh ? cnMonthTitle(calM) : _moEn[calM], key: const ValueKey('calTitle'), style: TextStyle(fontFamily: zh ? 'QingbanSong' : kFont, fontSize: 22, height: 1.2, fontWeight: FontWeight.w700, color: pal.label)),
        const SizedBox(width: 6),
        Text('$calY', style: TextStyle(fontSize: 13, height: 1.2, color: pal.label2, fontFeatures: const [FontFeature.tabularFigures()])),
      ]),
      if (many) ...[const SizedBox(width: 6), Padding(padding: const EdgeInsets.only(top: 3), child: LineIcon('M1.5 3.75 6 8.25l4.5-4.5', size: 11, box: 12, stroke: 2, color: pal.label2))],
    ]);
    final small = TextStyle(fontSize: 13, height: 1.3, color: pal.label2);
    final narrow = MediaQuery.sizeOf(context).width <= 350, side = narrow ? 8.0 : 16.0;
    // the two arrows stand over the last two columns of the month, 六 and 日 ([cellW] is a column's width)
    Widget head(double cellW) => Row(children: [
      // the day she picked, large: the page's one big number (乙)
      Semantics(
        label: '${dayLong(k, zh)}${lu == null ? '' : '，农历${lu.name}'}${ll != null && ll.red ? '，${ll.text}' : ''}',
        excludeSemantics: true,
        child: Text('${d.day}', key: const ValueKey('calDay'), style: TextStyle(fontFamily: season ? DaysSeason.song : null, fontSize: 84, height: 1, fontWeight: FontWeight.w700, letterSpacing: season ? -1 : -3, color: season ? ink.seal : pal.label, fontFeatures: const [FontFeature.tabularFigures()])),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          () {
            final word = Text('${zh ? '周${_wdZh[d.weekday - 1]}' : _wdLongEn[d.weekday - 1]}${k == t ? l(' · Today', ' · 今天') : ''}', key: const ValueKey('calWeekday'), maxLines: 1, style: small.copyWith(fontWeight: FontWeight.w600, color: pal.label));
            // "Wednesday · Today" on a very narrow phone
            return zh ? word : FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: word);
          }(),
          if (card)
            const SizedBox(height: 8)
          else
          many
              ? Semantics(
                  button: true,
                  label: monthName(calY, calM, zh),
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: const ValueKey('calPick'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _pickMonth(zh),
                    child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 44), child: Align(alignment: Alignment.centerLeft, widthFactor: 1, child: FittedBox(fit: BoxFit.scaleDown, child: month))),
                  ),
                )
              : Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: FittedBox(fit: BoxFit.scaleDown, child: month)),
          if (lu != null)
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(text: '${lu.ganzhi}年 · ${lu.name}', children: [
                  if (ll != null && ll.red) TextSpan(text: ' · ${ll.text}', style: TextStyle(fontWeight: FontWeight.w600, color: ink.word)),
                ]),
                key: const ValueKey('calLunar'),
                maxLines: 1,
                style: small,
              ),
            ),
        ]),
      ),
      if (!card) ...[
        arrow(true, canPrev),
        SizedBox(width: math.max(0, cellW - 44)),
        arrow(false, canNext),
      ],
    ]);
    if (card) {
      // the month in Song over the year alone (Tengbo: "二月下面 就直接写2027就好 不用再写别的了 不然太多了")
      final title = Column(mainAxisSize: MainAxisSize.min, children: [
        Text(cnMonthTitle(calM), key: const ValueKey('calTitle'), style: TextStyle(fontFamily: DaysSeason.song, fontSize: 26, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: 4, color: sp.title)),
        const SizedBox(height: 2),
        Text('$calY', key: const ValueKey('calYear'), style: TextStyle(fontSize: 13, height: 1.2, letterSpacing: 1, color: sp.sub, fontFeatures: const [FontFeature.tabularFigures()])),
      ]);
      final headRow = Row(children: [
        arrow(true, canPrev),
        Expanded(
          child: Center(
            child: many
                ? Semantics(
                    button: true,
                    label: monthName(calY, calM, zh),
                    excludeSemantics: true,
                    child: GestureDetector(
                      key: const ValueKey('calPick'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _pickMonth(zh),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: title)),
                          const SizedBox(width: 6),
                          LineIcon('M1.5 3.75 6 8.25l4.5-4.5', size: 12, box: 12, stroke: 2, color: sp.title),
                        ]),
                      ),
                    ),
                  )
                : Semantics(label: monthName(calY, calM, zh), excludeSemantics: true, child: title),
          ),
        ),
        arrow(false, canNext),
      ]);
      final edge = narrow ? 8.0 : 16.0;
      return Column(key: const ValueKey('calCard'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: EdgeInsets.fromLTRB(edge, 2, edge, 0),
          child: Container(
            key: const ValueKey('springCal'),
            clipBehavior: Clip.antiAlias,
            foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: DaysSeason.hair(pal.dark))),
            decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(20)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SpringMonthHead(look: sp, child: headRow),
              Padding(padding: const EdgeInsets.fromLTRB(16, 4, 12, 8), child: head(0)),
              Opacity(opacity: first1 ? .5 : 1, child: Padding(padding: const EdgeInsets.symmetric(horizontal: DaysSeason.gridSide), child: _pager(pal, zh, narrow))),
              if (_springMonth(calY, calM)) _springLine(pal, ink, 16),
              if (!first1) Padding(padding: const EdgeInsets.only(bottom: 10), child: _legendCn(pal, ink, l, side: 16)) else const SizedBox(height: 12),
            ]),
          ),
        ),
        _dayCn(pal, ink, zh, l),
      ]);
    }
    return Column(key: const ValueKey('calCard'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (c, box) {
        final cellW = (box.maxWidth - 2 * side) / 7;
        return Padding(padding: EdgeInsets.fromLTRB(20, 16, math.max(0, side + cellW / 2 - 22), 10), child: head(cellW));
      }),
      Opacity(opacity: first1 ? .5 : 1, child: Padding(padding: EdgeInsets.symmetric(horizontal: side), child: _pager(pal, zh, narrow))),
      if (season && _springMonth(calY, calM)) _springLine(pal, ink, 20),
      if (!first1) _legendCn(pal, ink, l),
      _dayCn(pal, ink, zh, l),
    ]);
  }

  /// 「节后轻断季 断食一天，点亮一盏灯」 under a month that has days of the season.
  Widget _springLine(Palette pal, _CnInk ink, double side) => Padding(
        key: const ValueKey('springLine'),
        padding: EdgeInsets.fromLTRB(side, 10, side, 0),
        child: Row(children: [
          PaperCut(CutArt.plum, color: ink.seal, size: 20),
          const SizedBox(width: 8),
          Text('节后轻断季', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ink.word)),
          const SizedBox(width: 8),
          Flexible(child: Text('断食一天，点亮一盏灯', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: pal.label2))),
        ]),
      );

  /// A month as dots (see [DayDot]), the 农历 day under each as before.
  Widget _gridCn(int y, int m, Palette pal, bool zh, bool narrow) {
    final ink = _CnInk(pal), t = dayKey(_now()), lead = (DateTime(y, m + 1, 1).weekday + 6) % 7, dim = DateTime(y, m + 2, 0).day;
    final offK = s.freeKeys(_now()), fm = fastDays(s.fasts);
    final mist = DaysSky.at(context, season: s.springLook(_now()));
    // 节后轻断季: 墨 dots, and a lantern for each day of the season
    final season = ink.season, sp = SpringDays(SpringColors(pal.dark), paper: true);
    final dot = season ? DaysSeason.dot(pal.dark) : (mist ? DaysSky.dot(pal.dark) : ink.pic), on = season ? DaysSeason.dotOn(pal.dark) : (mist ? DaysSky.dotOn : (ink.sky ? DaysOnSky.inkOn(pal.dark) : ink.onInk)), soft = season ? DaysSeason.dotSoft(pal.dark) : (mist ? DaysSky.dotSoft(pal.dark) : (ink.sky ? DaysOnSky.inkSoft(pal.dark) : ink.soft));
    final cellW = (MediaQuery.sizeOf(context).width - (narrow ? 16 : 32) - (season && !DaysOnSky.lay(s, _now()) ? 2 * DaysSeason.gridSide : 0)) / 7, box = math.min(cellW, 52.0).floorToDouble();
    // The ring of the chosen day reaches the foot of its box, so the 农历 line keeps [air] from it (0.333.1; Tengbo,
    // 2026-12-28: "外面的这个圆圈 … 好像遮住下面的那个字了").
    const air = 3.0;
    final lunar = isChina, cellH = lunar ? box + air + 13 : box;
    final cells = <Widget>[
      for (final w in zh ? _wdZh : _wdEn)
        Center(child: Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(w, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: pal.label2)))),
      for (var i = 0; i < lead; i++) SizedBox(height: cellH),
    ];
    for (var d = 1; d <= dim; d++) {
      final k = '$y-${(m + 1).toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
      final st = dayStatus(k, s.fasts, s.flex.used, offK), fut = k.compareTo(t) > 0, sel = k == selDay, today = k == t;
      // Bluemoon: a day kept only by Ramadan (or a sunset fast after it) is night blue, never an everyday goal ("B · Night-blue
      // days", 2026-12-10)
      final night = !isChina && st == 'done' && ramNightDay(fm[k]);
      final lu = lunar ? lunarLabel(k) : null;
      final lbl = '${dayLong(k, zh)}${lu == null ? '' : '，${lu.red ? lu.text : '农历${lunarOf(k)!.name}'}'}${switch (st) {
        'done' => night ? (zh ? '，斋月守斋' : ', Ramadan fast kept') : (zh ? '，已完成' : ', fast done'),
        'flex' => zh ? '，弹性日' : ', cheat day',
        'off' => zh ? '，休息' : ', time off',
        'early' => zh ? '，提前结束' : ', ended early',
        _ => '',
      }}';
      final lamp = season && springDayOf(k, preview: s.springPreview) != null, lit = lamp && (st == 'done' || st == 'early');
      cells.add(Semantics(
        button: true,
        selected: sel,
        label: lit ? '$lbl，灯已点亮' : lbl,
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey('day-$k'),
          behavior: HitTestBehavior.opaque,
          onTap: () => tapDay(k),
          child: lamp
              ? LanternCell(
                  key: ValueKey('lamp-$k'),
                  day: d,
                  height: cellH,
                  look: sp,
                  selected: sel,
                  lunar: lu,
                  // as large as the dots beside it, the 农历 line where theirs is
                  scale: (box - 10) / 32,
                  lunarTop: box + air,
                  state: st == 'done' || st == 'early' ? LampState.lit : (today ? LampState.today : (fut ? LampState.future : LampState.pale)),
                )
              : SizedBox(
            height: cellH,
            child: Column(children: [
              SizedBox.square(
                dimension: box,
                child: CustomPaint(
                  key: ValueKey('dot-$k'),
                  painter: DayDot(st, part: dayPart(fm[k]), text: '$d', today: today, sel: sel, ahead: fut, ink: night ? ramNightOf(pal) : dot, onInk: night ? eidMoon : on, soft: soft, warm: ink.warm, dim: pal.label2, plain: pal.label, over: ink.sky || ((mist || season) && pal.dark) ? pal.label : null, pad: 5),
                ),
              ),
              if (lu != null) ...[
                const SizedBox(height: air),
                Text(lu.text,
                    key: const ValueKey('lunar'),
                    maxLines: 1,
                    overflow: TextOverflow.visible,
                    softWrap: false,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(fontSize: 9.5, height: 11 / 9.5, fontWeight: lu.red ? FontWeight.w600 : FontWeight.w400, color: lu.red ? ink.word : pal.label2)),
              ],
            ]),
          ),
        ),
      ));
    }
    final rows = <Widget>[];
    for (var i = 0; i < cells.length; i += 7) {
      rows.add(Row(children: [for (var j = i; j < i + 7; j++) Expanded(child: j < cells.length ? cells[j] : const SizedBox())]));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }

  Widget _legendCn(Palette pal, _CnInk ink, String Function(String, String) l, {double side = 20}) {
    final mist = DaysSky.at(context, season: s.springLook(_now())), season = ink.season;
    final dot = season ? DaysSeason.dot(pal.dark) : (mist ? DaysSky.dot(pal.dark) : ink.pic), on = season ? DaysSeason.dotOn(pal.dark) : (mist ? DaysSky.dotOn : (ink.sky ? DaysOnSky.inkOn(pal.dark) : ink.onInk)), soft = season ? DaysSeason.dotSoft(pal.dark) : (mist ? DaysSky.dotSoft(pal.dark) : (ink.sky ? DaysOnSky.inkSoft(pal.dark) : ink.soft));
    Widget item(String txt, String st, [Color? fill]) => Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox.square(dimension: 12, child: CustomPaint(painter: DayDot(st, part: .55, ink: fill ?? dot, onInk: on, soft: soft, warm: ink.warm, dim: pal.label2, pad: .5))),
          const SizedBox(width: 5),
          Text(txt, style: TextStyle(fontSize: 12, color: pal.label2)),
        ]);
    return Padding(
      key: const ValueKey('legend'),
      padding: EdgeInsets.fromLTRB(side, 10, side, 4),
      child: Wrap(spacing: 14, runSpacing: 6, children: [
        item(l('Goal reached', '达成目标'), 'done'),
        item(l('Ended early', '提前结束'), 'early'),
        if (!s.care) item(l('Cheat day', '弹性日'), 'flex'),
        item(l('Time off', '休息'), 'off'),
        if (!isChina && s.fasts.any(_sacred)) item(l('Ramadan', '斋月'), 'done', ramNightOf(pal)),
      ]),
    );
  }

  /// The chosen day under the calendar: each fast that ended on it with its hours, its goal, its times and the
  /// stages it came to, down one line of time; or, for a day without one, the way to add it.
  Widget _dayCn(Palette pal, _CnInk ink, bool zh, String Function(String, String) l) {
    final t = dayKey(_now()), k = selDay ?? t, now = _now(), z = zh ? 1 : 0;
    final list = [...(fastDays(s.fasts)[k] ?? const <Fast>[])]..sort((a, b) => a.end!.compareTo(b.end!));
    final fl = s.flex.used.contains(k), none = list.isEmpty && !fl, cur = s.cur, run = k == t && cur != null;
    final canCheat = !s.care && flexBlock(k, flex: s.flex, fasts: s.fasts, off: s.off, free: s.bdays(now), cur: cur == null ? null : Fast(start: cur.start, goalH: cur.goalH), now: now).isEmpty;
    final sub = TextStyle(fontSize: 14, height: 1.4, color: pal.label2, fontFeatures: const [FontFeature.tabularFigures()]);
    Widget pill(String key, String txt, VoidCallback? onTap, {double h = 44, double pad = 16, bool solid = false}) {
      final box = Container(
        constraints: BoxConstraints(minHeight: h),
        padding: EdgeInsets.symmetric(horizontal: pad),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: solid ? ink.ink : pal.fill, borderRadius: BorderRadius.circular(999)),
        child: Text(txt, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: solid ? ink.onInk : pal.label)),
      );
      return onTap == null ? box : Pressable(key: ValueKey(key), scale: .96, onTap: onTap, child: box);
    }

    const feelTx = {'easy': ['easy', '轻松'], 'ok': ['okay', '还行'], 'hard': ['hard', '有点难']};
    Widget fast(Fast f) {
      final h = hours(f), dn = isDone(f), over = h - f.goalH, fe = feelOf(f);
      final goal = [
        dn ? l('Goal reached', '达成目标') : l('Ended early', '提前结束'),
        zh ? '目标 ${durTxt(f.goalH, true)}' : 'goal ${durTxt(f.goalH, false)}',
        if (dn && over >= 1 / 60) zh ? '多 ${durTxt(over, true)}' : '+${durTxt(over, false)}',
      ].join(' · ');
      final when = ['${clockMs(f.start)} → ${clockMs(f.end!)}', if (fe != null) zh ? '感觉${feelTx[fe]![1]}' : 'felt ${feelTx[fe]![0]}'].join(' · ');
      final hl = HealthLink.i.lineFor(f, zh);
      // the stages it came to, inside its plan; none in Care mode, as everywhere
      final passed = s.care || _sacred(f) ? const <int>[] : stagesPassed(f), hotAt = flameSpell(f) == null ? -1 : passed.indexWhere((i) => body[i].id == 'switch');
      Widget line(bool show, bool warm) => Expanded(child: Container(width: 2, color: !show ? const Color(0x00000000) : (warm ? ink.warm.withValues(alpha: .6) : pal.label3.withValues(alpha: .45))));
      return Pressable(
        // two fasts ended in the same millisecond have one id: the second keeps its row all the same
        key: ValueKey(list.indexWhere((x) => x.id == f.id) == list.indexOf(f) ? 'dd-${f.id}' : 'dd-${f.id}-2'),
        onTap: () => fastSheet(context, s, f, onSaved: _saved, days: !DaysOnSky.at(context, s, _now())),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(durTxt(h, zh), key: ValueKey('ddHours-${f.id}'), style: TextStyle(fontSize: 28, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -.4, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()])),
                const SizedBox(height: 4),
                Row(children: [
                  // a check for a goal reached, and nothing in its place for an early end
                  if (dn) ...[
                    Container(
                      key: ValueKey('ddMark-${f.id}'),
                      width: 16,
                      height: 16,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: ink.ink, shape: BoxShape.circle),
                      child: LineIcon(LineIcon.check, size: 11, stroke: 3, color: ink.onInk),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Flexible(child: Text(goal, style: sub)),
                ]),
                Text(hl == null ? when : '$when\n$hl', style: sub),
              ]),
            ),
            const SizedBox(width: 12),
            pill('', l('Edit', '编辑'), null, h: 36, pad: 14),
          ]),
          if (passed.length > 1) ...[
            const SizedBox(height: 12),
            Column(key: ValueKey('ddStages-${f.id}'), children: [
              for (var n = 0; n < passed.length; n++)
                SizedBox(
                  height: 34,
                  child: Row(children: [
                    SizedBox(
                      width: 24,
                      child: Column(children: [
                        line(n > 0, hotAt >= 0 && n > hotAt),
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: n == hotAt ? ink.warm.withValues(alpha: pal.dark ? .2 : .14) : pal.fill, shape: BoxShape.circle),
                          child: StageSign(body[passed[n]].id, size: 13, color: n == hotAt ? ink.warmInk : pal.label),
                        ),
                        line(n < passed.length - 1, hotAt >= 0 && n >= hotAt),
                      ]),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(nowTx[body[passed[n]].id]!.n[z], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, height: 1.25, fontWeight: FontWeight.w500, color: n == hotAt ? ink.warmInk : pal.label))),
                    const SizedBox(width: 8),
                    Text(clockMs(f.start + body[passed[n]].from * H), style: sub),
                  ]),
                ),
            ]),
          ],
        ]),
      );
    }

    final kids = <Widget>[
      if (none) ...[
        Text(k.compareTo(t) > 0 ? l('Nothing here yet', '这天还没有记录') : (run ? _runNote(l) : (s.bdays(now).contains(k) ? l('Your birthday, a free day', '你的生日，自由日') : (k == t ? l('Nothing logged today yet', '今天还没有断食记录') : l('No fast on this day', '这一天没有断食')))), key: const ValueKey('dayNote'), style: TextStyle(fontSize: 15, height: 1.35, color: pal.label2)),
        if (k.compareTo(t) <= 0 && !run)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(children: [
              Expanded(child: pill('addDay', l('Add a fast', '补记断食'), () => fastSheet(context, s, null, addKey: k, onSaved: _saved, days: !DaysOnSky.at(context, s, _now())))),
              if (canCheat) ...[const SizedBox(width: 8), Expanded(child: pill('cheatDay', l('Use a cheat day', '使用弹性日'), () => cheatSheet(context, s, null, k)))],
            ]),
          ),
      ],
      for (final (i, f) in list.indexed) ...[
        if (i > 0) Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Container(height: .5, color: pal.separator)),
        fast(f),
      ],
      if (fl) ...[
        if (list.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Container(height: .5, color: pal.separator)),
        Row(key: const ValueKey('dd-flex'), children: [
          SizedBox.square(dimension: 28, child: CustomPaint(painter: DayDot('flex', ink: ink.ink, onInk: ink.onInk, soft: ink.soft, warm: ink.warm, dim: pal.label2, pad: 1))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l('Cheat day', '弹性日'), style: TextStyle(fontSize: 17, height: 1.25, fontWeight: FontWeight.w600, color: pal.label)),
              Text(l('Your streak holds, and doesn’t grow.', '连续记录保持不变，但不增加。'), style: sub),
            ]),
          ),
        ]),
      ],
    ];
    return TweenAnimationBuilder<double>(
      key: ValueKey('dd-$k-$_ddIn'),
      tween: Tween(begin: _reduce ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: _page,
      builder: (context, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, -6 * (1 - v)), child: child)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: _cnCard(context, pal, key: _ddKey, padding: const EdgeInsets.all(16), clip: Clip.none, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: kids)),
      ),
    );
  }
}


// ---------- before the first fast (0.325.0, one card since 0.326.0): things to look at now ----------

/// 轻伴's Days before a fast is finished (Tengbo, 2026-12-27, after a friend's first minutes with the app: "对于一个新用户来说 …
/// 没有任何的之前的记录 这个app对她来说 就是空的 … 她有点无从下手 … 尤其是在日子上 … 不要给人感觉就是 哦没了", "怎么去弥补这个新用户第一天
/// 的体验 非常非常非常重要"). In place of the made-up week marked 示例 stands one card, 「可以先逛逛」: the things that are
/// there before any fast, each a row that goes there, and 开始断食 at its foot.
///
/// 0.325.0 had two cards, his first pick "丙 两样都要": her plan laid out as a line of time over three of these rows.
/// The same evening, with it built: "如果两样都有的话 太多了 太杂了 … 我觉得还是做乙吧 就是任务 但是我觉得多加一个 就是 可以让用户创建账号
/// 然后登入 这样就可以备份你的断食". So since 0.326.0 it is "乙": the rows alone, all that apply, and one more for signing in.
///
/// The rows: the close-up of the Moon or Sun, the sky that can be held (only while Today has stars), the Home Screen
/// widget (iPhone), what the body goes through on a fast (the stages' pages for a fast that has not begun,
/// [cnStagesAhead]; not in Care mode), 搭子, and signing in to back the fasts up (only signed out, where there is a
/// server). The card leaves for good once a fast is finished. Its limits: nothing made up; never a stage beyond the
/// plan; no ticks, counts or rewards on the rows; and nothing here ever shows on Today or as a popup or a notification.
class DaysFirst {
  /// Off: the made-up week of 0.324 (`_firstUse`).
  static const on = true;

  /// Whether this phone has the app's Home Screen widgets to put out: an iPhone, and for Bluemoon an Android phone too.
  static bool Function() widgets = () => defaultTargetPlatform == TargetPlatform.iOS || (!isChina && defaultTargetPlatform == TargetPlatform.android);

  /// How a widget is put on the Home Screen, by the phone's system: iOS 18 moved it behind Edit (Apple's iPhone User
  /// Guide, "Add widgets"; read 2026-12-27), before that it was the "+" at the top left. 0 = not known, the newer words.
  /// On Android the list opens from the Home Screen's own menu, and the widget is held and dropped.
  /// A step in 中文 is short enough for one line, so no name of a button is broken in two.
  static List<String> widgetSteps(int iosMajor, {bool zh = true, bool android = false}) {
    if (android) {
      return zh
          ? const ['长按桌面的空白处。', '点「小组件」，找到「轻伴」。', '长按喜欢的那个，拖到桌面上。']
          : const ['Touch and hold an empty spot on your Home Screen.', 'Tap Widgets, then find Bluemoon.', 'Touch and hold the one you like, then drop it in place.'];
    }
    final old = iosMajor > 0 && iosMajor < 18;
    return zh
        ? [
            '长按桌面的空白处，直到图标抖动。',
            if (old) '点左上角的「+」，搜「轻伴」。' else ...['点左上角的「编辑」。', '点「添加小组件」，搜「轻伴」。'],
            '选一个大小，点「添加小组件」。',
          ]
        : [
            'Touch and hold an empty spot on your Home Screen until the icons jiggle.',
            if (old) 'Tap + at the top left, then search for Bluemoon.' else ...['Tap Edit at the top left.', 'Tap Add Widget, then search for Bluemoon.'],
            'Pick a size, then tap Add Widget.',
          ];
  }
}

extension _DaysFirstView on DaysState {
  /// The page's one card before a first fast: on the sky Today's own card, elsewhere the group it was.
  Widget _firstCard(Palette pal, Widget child, {Key? key, required EdgeInsets padding, Color? edge}) => pal is _OnSkyPalette
      ? Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), child: _cnCard(context, pal, key: key, padding: padding, child: child))
      : _group(pal, child, key: key, padding: padding, edge: edge);

  Widget _firstLook(Palette pal, bool zh, String Function(String, String) l) {
    final ink = _CnInk(pal), t = _now(), paper = s.springLook(t);
    final mist = DaysSky.at(context, season: paper);
    final moon = SkyNow.of(s, t).moon >= .5;
    // the sky can be held only while Today has its stars
    final stars = QbSky.real && QbSky.lines && QbSky.show(SkyNow.look(s, t, dim: pal.dark).stars, paper) > .5;
    void today() => widget.onGoToday();
    final run = s.cur;
    // what the body goes through: a running fast has the real sheet, with what is now and what has passed; before
    // one, the same pages for a fast from the time she usually starts (from now where she gave none)
    void stages() {
      if (run != null) return nowSheet(context, s);
      final us = s.usualStart, d = DateTime.fromMillisecondsSinceEpoch(t);
      final usual = us != null && RegExp(r'^\d\d?:\d\d$').hasMatch(us);
      final hm = usual ? us.split(':') : const ['0', '0'];
      cnStagesAhead(
        context,
        s,
        at: body.first.id,
        start: usual ? DateTime(d.year, d.month, d.day, int.parse(hm[0]), int.parse(hm[1])).millisecondsSinceEpoch : t - t % 60000,
        goalH: s.plan.fast.toDouble(),
        fromNow: !usual,
      );
    }

    final all = <({String id, String icon, String title, String sub, VoidCallback go})>[
      (
        id: 'orb',
        icon: moon ? Ph.cn(Ph.moon, LineIcon.moon) : Ph.cn(Ph.sun, LineIcon.sun),
        title: moon ? l('Pull down the Moon', '下拉今天的月亮') : l('Pull down the Sun', '下拉今天的太阳'),
        sub: moon ? l('The real Moon, close up', isChina ? '真实的月面，可以当屏保' : '真实的月面，近看') : l('The real Sun, close up', isChina ? '真实的太阳，可以当屏保' : '真实的太阳，近看'),
        go: () {
          today();
          s.showOrb?.call();
        },
      ),
      if (stars) (id: 'sky', icon: Ph.cn(Ph.star, LineIcon.star), title: l('Hold the sky', '按住星空'), sub: l('See the constellations above you', '看看你头顶现在的星座'), go: today),
      if (DaysFirst.widgets()) (id: 'widget', icon: Ph.cn(Ph.squaresFour, LineIcon.grid), title: l('Add the Moon widget', '把月亮放到桌面'), sub: l('Your fast on the Home Screen', '小组件：不打开也看得到'), go: () => _widgetHow(context, l)),
      if (!s.care) (id: 'body', icon: Ph.cn(Ph.path, LineIcon.path), title: l('See what your body does', '断食时身体会经过什么'), sub: l('Each stage of a fast, on its own page', '一段一页，先看看也行'), go: stages),
      if (s.friends.enabled) (id: 'friends', icon: Ph.cn(Ph.users, LineIcon.friends), title: l('Fast with a friend', dz('叫上一个朋友')), sub: l('Alone is fine. Together is more fun.', '一个人也行，两个人更有意思'), go: () => s.goTab?.call(2)),
      // signing in, where there is a server and she is signed out: the same sheet as the card after a first goal
      if (CloudCfg.ready && !s.cloud.signedIn) (id: 'account', icon: Ph.cn(Ph.cloudUp, LineIcon.cloudUp), title: l('Sign in to back up', '登录，备份你的断食'), sub: l('Keep your fasts on a new phone', '换手机也带得走'), go: () => frSignInSheet(context, s, save: true)),
      // Bluemoon's own, only while nothing is logged at all: bring the old fasts over (轻伴 has no Import)
      if (!isChina && s.fasts.isEmpty) (id: 'import', icon: LineIcon.importIn, title: l('Bring your past fasts', '导入以前的断食记录'), sub: l('From Zero and other apps', '来自 Zero 和其他应用'), go: () => importSheet(context, s)),
    ];
    final rows = all;
    const hues = ['week', 'burn', 'avg', 'weight'];
    return _firstCard(
      pal,
      key: const ValueKey('firstLook'),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      edge: ink.season ? DaysSeason.hair(pal.dark) : null,
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l('Take a look around', '可以先逛逛'), style: TextStyle(fontSize: 20, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: -.3, color: pal.label)),
        const SizedBox(height: 3),
        Text(run == null ? l('Ready now, no fast needed.', '这些现在就能看，不用等断食。') : l('Try these while you fast.', '这些现在就能看。'), key: const ValueKey('firstLead'), style: TextStyle(fontSize: 14, height: 1.4, color: pal.label2)),
        const SizedBox(height: 8),
        for (final (i, r) in rows.indexed) ...[
          if (i > 0) Padding(padding: const EdgeInsets.only(left: 48), child: Container(height: .5, color: pal.label.withValues(alpha: pal.dark ? .16 : .1))),
          Semantics(
            button: true,
            label: '${r.title}${zh ? '，' : ', '}${r.sub}',
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('firstRow_${r.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                Haptics.play('select');
                r.go();
              },
              child: SizedBox(
                height: 60,
                child: Row(children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      // each in a colour of the page's 雾色; ink on the season's paper and with Increase Contrast
                      color: mist ? Color.alphaBlend(DaysSky.sky(hues[i % hues.length], pal.dark).withValues(alpha: pal.dark ? .42 : .34), pal.card) : Color.alphaBlend(pal.label.withValues(alpha: pal.dark ? .12 : .06), pal.card),
                    ),
                    child: LineIcon(r.icon, size: 20, color: pal.label),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, height: 1.25, fontWeight: FontWeight.w600, color: pal.label)),
                      const SizedBox(height: 1),
                      Text(r.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  LineIcon(LineIcon.chev, size: 11, box: 14, stroke: 2, color: pal.label3),
                  const SizedBox(width: 2),
                ]),
              ),
            ),
          ),
        ],
        // the way to Today's Start, only while no fast runs (Tengbo, 2026-12-11: "开始断食了 … 就不应该再出现 这个开始断食的按键了")
        if (run == null) ...[
          const SizedBox(height: 10),
          Semantics(
            button: true,
            child: Pressable(
              key: const ValueKey('goToday'),
              scale: .97,
              onTap: widget.onGoToday,
              child: Container(
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: pal.label, borderRadius: BorderRadius.circular(25)),
                child: Text(l('Start a fast', '开始断食'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: ink.onInk)),
              ),
            ),
          ),
        ],
      ]),
    );
  }

  /// How the widget gets onto the Home Screen: no app can open the system's own list, so three plain steps.
  void _widgetHow(BuildContext context, String Function(String, String) l) {
    final look = CnBodyLook.of(SkyScope.of(context), Palette.of(context));
    showSheet(
      context,
      look: look.sheet,
      (c) => look.wrap(Builder(builder: (c) {
        final p = Palette.of(c), steps = DaysFirst.widgetSteps(HomeWidgets.iosMajor(), zh: l('', 'zh') == 'zh', android: !isChina && defaultTargetPlatform == TargetPlatform.android);
        return Column(key: const ValueKey('widgetHow'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          SheetHead(l('Add the Moon widget', '把月亮放到桌面'), lede: l('See your fast without opening Bluemoon.', '不打开轻伴，在桌面上也能看到月亮。')),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(14)),
              child: Column(children: [
                for (final (i, st) in steps.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: p.label),
                        child: Text('${i + 1}', style: TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w700, color: p.card, fontFeatures: const [FontFeature.tabularFigures()])),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Padding(padding: const EdgeInsets.only(top: 1), child: Text(st, style: TextStyle(fontSize: 16, height: 1.4, color: p.label)))),
                    ]),
                  ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Semantics(
              button: true,
              child: Pressable(
                key: const ValueKey('widgetHowOk'),
                scale: .97,
                onTap: () => Navigator.of(c).pop(),
                child: Container(
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: p.label, borderRadius: BorderRadius.circular(25)),
                  child: Text(l('Got it', '知道了'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: p.card)),
                ),
              ),
            ),
          ),
        ]);
      })),
    );
  }
}
