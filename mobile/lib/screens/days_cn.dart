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
class _CnInk {
  final Palette pal;
  const _CnInk(this.pal);
  Color get ink => pal.label;
  Color get onInk => pal.dark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
  Color get soft => pal.label3.withValues(alpha: pal.dark ? .5 : .38);
  Color get warm => FuelColors(pal.dark).fat;
  Color get warmInk => FuelColors(pal.dark).fatInk;
  Color get seal => pal.dark ? const Color(0xFFFF7A6E) : const Color(0xFFB7312C);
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

  static bool at(BuildContext c, {required bool season}) => on && !season && !MediaQuery.highContrastOf(c);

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

// ---------- a ring that closes at her own goal ----------

/// Fat burning as a ring (0.322.0; Tengbo, 2026-12-27, of the bars that stood here as on the average beside them: "其中一个要
/// 换成别的chart 或者更有创意的数据表达 我觉得燃脂时长可以考虑一下", then "可以更像apple健康的那个环一样", and from three thick rings on real pages
/// picked "1 合上的环"). It starts at the top at the 12th hour of a fast and closes at her own goal, and there it stops:
/// a fast that ran on has the same whole ring, one that ended early stops where it came to, in the same orange.
///
/// Apple keeps its Activity rings for Move, Exercise and Stand and asks apps not to copy them for other data (Human
/// Interface Guidelines, "Activity rings"), so this stays clearly another thing: one orange, one ring for one fast,
/// never two or three inside each other and never on black.
void _burnRing(Canvas cv, Offset o, double d, double share, Color warm, {bool strong = false}) {
  final w = d * .172, r = (d - w) / 2, box = Rect.fromCircle(center: o, radius: r);
  Paint line() => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = w;
  cv.drawCircle(o, r, line()..color = warm.withValues(alpha: strong ? .32 : .15));
  final sweep = 2 * math.pi * share.clamp(0.0, 1.0);
  if (sweep <= .01) return;
  final light = Color.lerp(warm, const Color(0xFFFFD39A), .38)!;
  if (sweep >= 2 * math.pi - .02) {
    // closed: the light goes round and comes back, so no seam is left where it began
    cv.drawCircle(o, r, line()..shader = SweepGradient(colors: [warm, light, warm], stops: const [0, .5, 1], transform: const GradientRotation(math.pi / 4)).createShader(box));
    return;
  }
  // the light begins under the round start, or its colour would jump there
  final cap = w / 2 / r;
  cv.drawArc(
      box,
      -math.pi / 2,
      sweep,
      false,
      line()
        ..shader = SweepGradient(colors: [light, warm], stops: [0, (sweep / (2 * math.pi)).clamp(.05, 1.0)], transform: GradientRotation(-math.pi / 2 - cap - .001)).createShader(box));
}

/// The ring on the closed tile, her latest fast, at the tile's lower right. It is as large as the words beside it leave
/// room for: [words] is how wide the number and its unit are, [row] how far their foot stands over the tile's.
class BurnRing extends CustomPainter {
  final double share, words, row;
  final Color warm;
  final bool strong;
  const BurnRing(this.share, {required this.words, required this.row, required this.warm, this.strong = false});

  static const most = 58.0, clear = 4.0;

  /// The ring on a tile of [size]: its centre and how wide it is.
  (Offset, double) at(Size size) {
    var d = most;
    Offset mid(double d) => Offset(size.width - d / 2, size.height - d / 2 + 2);
    bool free(double d) {
      final o = mid(d), foot = size.height - row;
      if (o.dy - d / 2 >= foot + clear) return true; // it stands under the words
      return o.dx > words && (o - Offset(words, foot)).distance >= d / 2 + clear;
    }

    while (d > row - clear + 2 && !free(d)) {
      d -= .5;
    }
    return (mid(d), d);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final (o, d) = at(size);
    _burnRing(canvas, o, d, share, warm, strong: strong);
  }

  @override
  bool shouldRepaint(BurnRing o) => o.share != share || o.words != words || o.row != row || o.warm != warm || o.strong != strong;
}

/// The week as seven rings, the hours of the day inside each and its name under it (the tile opened).
class BurnWeek extends CustomPainter {
  final List<double> share, h;
  final List<String> under;
  final int bold;
  final Color warm, text, text2;
  final bool strong;
  const BurnWeek(this.share, this.h, {required this.under, required this.bold, required this.warm, required this.text, required this.text2, this.strong = false});

  static const height = 62.0;

  @override
  void paint(Canvas canvas, Size size) {
    final col = size.width / 7, d = math.min(col - 5, 42.0);
    void word(String s, Offset c, double size, Color color, {bool on = false, double? fit}) {
      TextPainter tp(double fs) => TextPainter(
            text: TextSpan(text: s, style: TextStyle(fontFamily: kFont, fontSize: fs, height: 1.2, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: color, fontFeatures: const [FontFeature.tabularFigures()])),
            textDirection: TextDirection.ltr,
          )..layout();
      var p = tp(size);
      if (fit != null && p.width > fit) {
        final fs = size * fit / p.width;
        p.dispose();
        p = tp(fs);
      }
      p.paint(canvas, c - Offset(p.width / 2, p.height / 2));
      p.dispose();
    }

    for (var i = 0; i < 7; i++) {
      final o = Offset(col * (i + .5), d / 2);
      _burnRing(canvas, o, d, share[i], warm, strong: strong);
      if (h[i] > 0) word(numTxt(h[i]).replaceAll(RegExp(r'\.0$'), ''), o, 12, text, on: true, fit: d * .6);
      word(under[i], Offset(o.dx, height - 8), 11, i == bold ? text : text2, on: i == bold);
    }
  }

  @override
  bool shouldRepaint(BurnWeek o) => true;
}

// ---------- the top of the page ----------

/// "晚上好，小满" over the day, with her picture.
class _CnHello extends StatelessWidget {
  final Store s;
  const _CnHello(this.s);
  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), now = _now(), d = Now.dt();
    final t = totals(everyday(s.fasts)), lu = lunarOf(dayKey(now)), a = s.cloud.auth;
    // counted from the day of her first fast (the app keeps no other first day)
    final n = t.n == 0 ? 0 : DateTime(d.year, d.month, d.day).difference(keyToDate(dayKey(t.since))).inDays + 1;
    final sub = [
      if (n > 0) zh ? '和轻伴的第 $n 天' : 'Day $n with Bluemoon',
      if (zh && lu != null) n > 0 ? lu.name : '农历${lu.name}',
      if (!zh || lu == null) dayLong(dayKey(now), zh),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 16, 18),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(daysHello(d.hour, s.name, zh), key: const ValueKey('daysHello'), maxLines: 1, style: TextStyle(fontSize: 28, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.3, color: pal.label)),
            ),
            const SizedBox(height: 3),
            Text(sub, key: const ValueKey('daysHelloSub'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, height: 1.3, color: pal.label2, fontFeatures: const [FontFeature.tabularFigures()])),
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
class _CnSum extends StatelessWidget {
  final Store s;
  final int play;
  const _CnSum(this.s, this.play);
  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context);
    final t = totals(everyday(s.fasts)), since = DateTime.fromMillisecondsSinceEpoch(t.since);
    // the name of each number is bold and in full ink, so it reads as that number's title (0.319.0)
    final cap = TextStyle(fontSize: 14, height: 1.3, fontWeight: FontWeight.w600, color: pal.label);
    final big = TextStyle(fontSize: 34, height: 1.1, fontWeight: FontWeight.w700, letterSpacing: -.6, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]);
    final unit = TextStyle(fontSize: 15, height: 1.2, fontWeight: FontWeight.w500, color: pal.label2);
    Widget cell(String key, String label, Widget num, String u, String? foot) => Semantics(
          key: ValueKey(key),
          container: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(label, maxLines: 1, style: cap),
            const SizedBox(height: 4),
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.bottomLeft, child: num)),
              const SizedBox(width: 5),
              Text(u, style: unit),
            ]),
            if (foot != null) ...[const SizedBox(height: 4), Text(foot, key: const ValueKey('totSince'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.3, color: pal.label2))],
          ]),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        key: const ValueKey('daysTotals'),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(20)),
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
class _CnTiles extends StatefulWidget {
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
      if (fin.isNotEmpty) 'week',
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
            children: [
              for (final id in list)
                _tile(id, pal, ink, zh, id == _open ? t : (id == _was ? 1 - t : 0.0), g),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(String id, Palette pal, _CnInk ink, bool zh, double o, double g) {
    final now = _now();
    // each tile in its own colour of the sky (not in the season, not with Increase Contrast)
    final sky = DaysSky.at(context, season: s.springLook(now));
    if (sky) pal = _SkyPalette(pal.dark);
    final hue = sky ? DaysSky.hue(id, pal.dark, ink.warm, ink.seal) : (id == 'burn' ? ink.warm : ink.ink);
    final wash = sky ? DaysSky.ground(id, pal.dark, pal.card) : null;
    // the tile's name is bold and in full ink (0.319.0; Tengbo: "数据的名称有一点点的淡化 … 加成粗体，就是更加明显一点")
    final cap = TextStyle(fontSize: 14, height: 1.3, fontWeight: FontWeight.w600, color: pal.label);
    final big = TextStyle(fontSize: 28, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -.4, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]);
    final unit = TextStyle(fontSize: 14, height: 1.2, fontWeight: FontWeight.w500, color: pal.label2);
    final note = TextStyle(fontSize: 13, height: 1.45, color: pal.label2);
    late final String label, value, u, say;
    late final Widget mini;
    Widget Function()? more;
    Color? glow;
    CustomPainter? ring;
    const miniH = 34.0;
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
        mini = Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final d in w)
            SizedBox.square(
              dimension: 16,
              child: CustomPaint(painter: DayDot(d.st, part: dayPart(fm[d.key]), ahead: d.ahead, ink: hue, onInk: ink.onInk, soft: ink.soft, warm: ink.warm, dim: pal.label2, pad: .5)),
            ),
        ]);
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
        if (!sky) glow = ink.warm;
        // her latest fast (on a plan over 12 hours) as a ring beside the number; it stands over the tile's foot, taller than the other small pictures
        final last = finished(everyday(s.fasts)).where((f) => f.goalH > flameFromH).fold<Fast?>(null, (a, f) => a == null || f.end! > a.end! ? f : a);
        final strong = MediaQuery.highContrastOf(context);
        final p = TextPainter(
          text: TextSpan(style: DefaultTextStyle.of(context).style.merge(big), text: value, children: [TextSpan(text: u, style: unit)]),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        ring = BurnRing((last == null ? 0.0 : burnShare(last)) * g.clamp(0.0, 1.0), words: p.width + 5, row: miniH + 12 + 3, warm: hue, strong: strong);
        p.dispose();
        mini = const SizedBox.shrink();
        more = () {
          final today = w.indexWhere((x) => x.key == dayKey(now));
          Widget cell(String key, String l, double v) => Expanded(
                child: Column(key: ValueKey(key), crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l, style: cap),
                  const SizedBox(height: 2),
                  Text.rich(TextSpan(text: numTxt(v), children: [TextSpan(text: zh ? ' 小时' : ' h', style: unit)]), style: big.copyWith(fontSize: 22)),
                ]),
              );
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              height: BurnWeek.height,
              child: Semantics(
                label: [for (var i = 0; i < 7; i++) if (w[i].burn > 0) zh ? '周${_wdZh[i]} ${numTxt(w[i].burn)} 小时' : '${dayLong(w[i].key, zh)}: ${numTxt(w[i].burn)} h'].join(zh ? '，' : ', '),
                child: CustomPaint(
                  key: const ValueKey('burnRings'),
                  painter: BurnWeek([for (final x in w) x.share * g.clamp(0.0, 1.0)], [for (final x in w) x.burn], under: zh ? _wdZh : _wdEn, bold: today, warm: hue, text: pal.label, text2: pal.label2, strong: strong),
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
                      under: [for (final x in wk) '${keyToDate(x.s).month}/${keyToDate(x.s).day}'],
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
              ground: wash == null ? pal.card : Color.lerp(wash[0], wash[1], .7)!,
              startWord: zh ? '起点' : 'Start',
              goalWord: zh ? '目标' : 'Goal',
              fontFamily: kFont,
            );
        mini = dial(false);
        more = () => _weightMore(pal, ink, zh, un, kg, ws, dial(true), note);
    }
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
          child: Stack(clipBehavior: Clip.none, children: [
            if (ring != null && o < .62) Positioned.fill(child: Opacity(opacity: (1 - o * 1.6).clamp(0.0, 1.0), child: CustomPaint(key: const ValueKey('burnRing'), painter: ring))),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: cap)),
                Transform.rotate(angle: math.pi * o, child: LineIcon('M1.5 3.75 6 8.25l4.5-4.5', size: 12, box: 12, stroke: 2, color: pal.label3)),
              ]),
              const SizedBox(height: 6),
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.bottomLeft, child: Text(value, key: ValueKey('tileNum-$id'), maxLines: 1, style: big))),
                const SizedBox(width: 5),
                Text(u, maxLines: 1, style: unit),
              ]),
              // the small picture gives way to the large one as the tile opens
              SizedBox(height: 12 * (1 - o)),
              ClipRect(child: Align(alignment: Alignment.topCenter, heightFactor: 1 - o, child: Opacity(opacity: (1 - o * 1.6).clamp(0.0, 1.0), child: SizedBox(height: miniH, child: ExcludeSemantics(child: mini))))),
            ]),
          ]),
        ),
      ),
    );
    return Container(
      key: _keys[id],
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(20),
        // the tile's sky, growing towards its foot; without it fat burning's tile has the body's warmth in one corner
        gradient: wash != null
            ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: wash)
            : glow == null
                ? null
                : RadialGradient(center: const Alignment(1.1, -1.2), radius: 1.5, colors: [Color.alphaBlend(glow.withValues(alpha: pal.dark ? .22 : .16), pal.card), pal.card], stops: const [0, .62]),
      ),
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
    return ColoredBox(
      color: pal.bg,
      child: SingleChildScrollView(
        key: const ValueKey('daysScroll'),
        controller: _scroll,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: EdgeInsets.fromLTRB(0, math.max(mq.padding.top + 10, 24), 0, 104 + mq.padding.bottom),
        child: DefaultTextStyle(
          style: TextStyle(fontFamily: kFont, fontSize: 17, color: pal.label, letterSpacing: -.2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _CnHello(s),
            if (first1) _firstUse(pal, zh, l) else _CnSum(s, play),
            _CnTiles(key: const ValueKey('cnTiles'), s: s, play: play, onOpened: _showBox),
            // in 节后轻断季 the calendar keeps its paper and lanterns (the season's round comes later)
            if (_cnCal) _calCn(pal, zh, l, first1) else _calendar(pal, zh, l, first1),
          ]),
        ),
      ),
    );
  }

  Widget _calCn(Palette pal, bool zh, String Function(String, String) l, bool first1) {
    final ink = _CnInk(pal), r = monthRange(), cur = calY * 12 + calM, canPrev = cur > r.$1, canNext = cur < r.$2, many = r.$1 < r.$2;
    final t = dayKey(_now()), k = selDay ?? t, d = keyToDate(k), lu = lunarOf(k), ll = lunarLabel(k);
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
                  child: LineIcon(prev ? 'M12.5 1.5 5.5 9l7 7.5' : 'M5.5 1.5 12.5 9l-7 7.5', size: 18, box: 18, stroke: 2, color: pal.label),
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
        child: Text('${d.day}', key: const ValueKey('calDay'), style: TextStyle(fontSize: 84, height: 1, fontWeight: FontWeight.w700, letterSpacing: -3, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()])),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('${zh ? '周${_wdZh[d.weekday - 1]}' : _wdLongEn[d.weekday - 1]}${k == t ? l(' · Today', ' · 今天') : ''}', key: const ValueKey('calWeekday'), maxLines: 1, style: small.copyWith(fontWeight: FontWeight.w600, color: pal.label)),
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
                  if (ll != null && ll.red) TextSpan(text: ' · ${ll.text}', style: TextStyle(fontWeight: FontWeight.w600, color: ink.seal)),
                ]),
                key: const ValueKey('calLunar'),
                maxLines: 1,
                style: small,
              ),
            ),
        ]),
      ),
      arrow(true, canPrev),
          SizedBox(width: math.max(0, cellW - 44)),
          arrow(false, canNext),
        ]);
    return Column(key: const ValueKey('calCard'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (c, box) {
        final cellW = (box.maxWidth - 2 * side) / 7;
        return Padding(padding: EdgeInsets.fromLTRB(20, 16, math.max(0, side + cellW / 2 - 22), 10), child: head(cellW));
      }),
      Opacity(opacity: first1 ? .5 : 1, child: Padding(padding: EdgeInsets.symmetric(horizontal: side), child: _pager(pal, zh, narrow))),
      if (!first1) _legendCn(pal, ink, l),
      _dayCn(pal, ink, zh, l),
    ]);
  }

  /// A month as dots (see [DayDot]), the 农历 day under each as before.
  Widget _gridCn(int y, int m, Palette pal, bool zh, bool narrow) {
    final ink = _CnInk(pal), t = dayKey(_now()), lead = (DateTime(y, m + 1, 1).weekday + 6) % 7, dim = DateTime(y, m + 2, 0).day;
    final offK = s.freeKeys(_now()), fm = fastDays(s.fasts);
    final mist = DaysSky.at(context, season: s.springLook(_now()));
    final dot = mist ? DaysSky.dot(pal.dark) : ink.ink, on = mist ? DaysSky.dotOn : ink.onInk, soft = mist ? DaysSky.dotSoft(pal.dark) : ink.soft;
    final cellW = (MediaQuery.sizeOf(context).width - (narrow ? 16 : 32)) / 7, box = math.min(cellW, 52.0).floorToDouble(), cellH = box + 13;
    final cells = <Widget>[
      for (final w in zh ? _wdZh : _wdEn)
        Center(child: Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(w, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: pal.label2)))),
      for (var i = 0; i < lead; i++) SizedBox(height: cellH),
    ];
    for (var d = 1; d <= dim; d++) {
      final k = '$y-${(m + 1).toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
      final st = dayStatus(k, s.fasts, s.flex.used, offK), fut = k.compareTo(t) > 0, sel = k == selDay, today = k == t;
      final lu = lunarLabel(k);
      final lbl = '${dayLong(k, zh)}${lu == null ? '' : '，${lu.red ? lu.text : '农历${lunarOf(k)!.name}'}'}${switch (st) {
        'done' => zh ? '，已完成' : ', fast done',
        'flex' => zh ? '，弹性日' : ', cheat day',
        'off' => zh ? '，休息' : ', time off',
        'early' => zh ? '，提前结束' : ', ended early',
        _ => '',
      }}';
      cells.add(Semantics(
        button: true,
        selected: sel,
        label: lbl,
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey('day-$k'),
          behavior: HitTestBehavior.opaque,
          onTap: () => tapDay(k),
          child: SizedBox(
            height: cellH,
            child: Column(children: [
              SizedBox.square(
                dimension: box,
                child: CustomPaint(
                  key: ValueKey('dot-$k'),
                  painter: DayDot(st, part: dayPart(fm[k]), text: '$d', today: today, sel: sel, ahead: fut, ink: dot, onInk: on, soft: soft, warm: ink.warm, dim: pal.label2, plain: pal.label, over: mist && pal.dark ? pal.label : null, pad: 5),
                ),
              ),
              if (lu != null)
                Text(lu.text,
                    key: const ValueKey('lunar'),
                    maxLines: 1,
                    overflow: TextOverflow.visible,
                    softWrap: false,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(fontSize: 9.5, height: 11 / 9.5, fontWeight: lu.red ? FontWeight.w600 : FontWeight.w400, color: lu.red ? ink.seal : pal.label2)),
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

  Widget _legendCn(Palette pal, _CnInk ink, String Function(String, String) l) {
    final mist = DaysSky.at(context, season: s.springLook(_now()));
    final dot = mist ? DaysSky.dot(pal.dark) : ink.ink, on = mist ? DaysSky.dotOn : ink.onInk, soft = mist ? DaysSky.dotSoft(pal.dark) : ink.soft;
    Widget item(String txt, String st) => Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox.square(dimension: 12, child: CustomPaint(painter: DayDot(st, part: .55, ink: dot, onInk: on, soft: soft, warm: ink.warm, dim: pal.label2, pad: .5))),
          const SizedBox(width: 5),
          Text(txt, style: TextStyle(fontSize: 12, color: pal.label2)),
        ]);
    return Padding(
      key: const ValueKey('legend'),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      child: Wrap(spacing: 14, runSpacing: 6, children: [
        item(l('Goal reached', '达成目标'), 'done'),
        item(l('Ended early', '提前结束'), 'early'),
        if (!s.care) item(l('Cheat day', '弹性日'), 'flex'),
        item(l('Time off', '休息'), 'off'),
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
      final passed = s.care ? const <int>[] : stagesPassed(f), hotAt = flameSpell(f) == null ? -1 : passed.indexWhere((i) => body[i].id == 'switch');
      Widget line(bool show, bool warm) => Expanded(child: Container(width: 2, color: !show ? const Color(0x00000000) : (warm ? ink.warm.withValues(alpha: .6) : pal.label3.withValues(alpha: .45))));
      return Pressable(
        key: ValueKey('dd-${f.id}'),
        onTap: () => fastSheet(context, s, f, onSaved: _saved),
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
              Expanded(child: pill('addDay', l('Add a fast', '补记断食'), () => fastSheet(context, s, null, addKey: k, onSaved: _saved))),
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
      child: Container(
        key: _ddKey,
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: kids),
      ),
    );
  }
}
