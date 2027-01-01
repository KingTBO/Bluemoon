// 轻伴's Friends under a 节气 painting (0.344.0; Tengbo, 2027-01-01: "Friends is a supposed to be a really fun feature, but at
// the moment it is not really fun or stand out", picked "乙 节气画" because both apps have a theme, "轻伴是节气 bluemoon是星座",
// with one part of the other way: "现在今天的日子的背景全部围绕 当天的时间段而变化 我觉得 搭子也需要这样 才能保证完全的统一").
//
// The page is the term's painting on top (lib/ui/term_art.dart) and one sheet of paper that comes up over its foot. The
// painting follows the sky of that minute as Today and Days do; the paper is dark with cream words under a dark sky and
// cream with ink words under a light one, and its buttons are solid in the words' colour (Today's Start rule).
//
// What the group shows did not change: the same names, states, days in a row, Cheer and 拍一拍, the seven days, the lit sky
// (今夜同辉). Nobody is placed in the painting, so nothing in it can be read as an order.
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show mapEquals;

import '../core/edition.dart';
import '../core/solar_terms.dart';
import '../core/sun.dart';
import '../state/season.dart';
import '../state/store.dart';
import '../ui/sheet.dart';
import '../ui/sky.dart';
import '../ui/term_art.dart';
import '../ui/theme.dart';
import '../ui/today_parts.dart' show Glass;
import 'friends_cheer.dart';
import 'friends_sky_cn.dart';

class FrHero {
  /// Off: the page of 0.343 (the group's name on the phone's own ground over the term's paper sky with its people as stars).
  static bool on = true;

  /// 轻伴 alone, and not in 节后轻断季, whose Friends keeps its night of 花灯 until its own painting is asked for ("节后轻断季
  /// 先等会儿 先把default给画完").
  static bool at(Store s, int now) => on && isChina && !s.springLook(now);

  /// The page itself: not with Increase Contrast, where the plain page reads best.
  static bool show(BuildContext c, Store s, int now) => at(s, now) && !MediaQuery.highContrastOf(c);

  /// Where the paper begins under the painting, in the painting's own 393-point frame, and how far its corners are round.
  static const sheetTop = 356.0, radius = 34.0;

  /// The first page has no list to show, so its painting stands taller.
  static const firstTop = 452.0;

  /// The sheets opened from the page are its paper too (0.345.0): cream or dark as the page is and not as the phone is, with
  /// the invite, what was copied and the question before joining said large, as the page says the group's name. Off: the
  /// phone's own sheets, as in 0.344.
  static bool sheets = true;

  /// The paper of the Friends page as it shows just now, which its sheets take; null on any other page (the cards of two
  /// or more groups, the season's lanterns, Increase Contrast, Bluemoon). The page says so each time it is drawn.
  static FrHeroLook? page;
}

/// Says to what is in a sheet that it lies on the page's paper, so the invite and the question before joining lay
/// themselves out as the page does.
class FrPaper extends InheritedWidget {
  final FrHeroLook look;
  const FrPaper({super.key, required this.look, required super.child});
  static FrHeroLook? of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<FrPaper>()?.look;
  @override
  bool updateShouldNotify(FrPaper o) => o.look.dark != look.dark;
}

/// The page's colours at one minute: the sky and the painting's tones, and the paper under them.
class FrHeroLook {
  final SkyTheme sky;
  final List<double> tones;
  const FrHeroLook(this.sky, this.tones);

  factory FrHeroLook.of(Store s, int now, {required bool dim}) {
    final h = sunHeight(placeInfo(s.place, now), now);
    return FrHeroLook(SkyTheme.real(h.alt, h.hour, dim: dim), termTones(h.alt, h.hour, dim: dim));
  }

  bool get dark => sky.dark;

  static const _cream = Color(0xFFF6F1E8), _ink = Color(0xFF14183A), _night = Color(0xFF15181C), _pale = Color(0xFFEFE9DC);

  /// The paper and the words on it.
  Color get paper => dark ? _night : _cream;
  Color get ink => dark ? _pale : _ink;

  // ---- the words on the painting ----
  // The term's name, its pentad and the glass buttons stand on the upper half of the sky (its bands 1 to 7). They are white
  // where the sky is deep and ink where it is light. For the few minutes in which the sky is neither, at dusk and at
  // dawn, a soft shade of the night (or of the paper) lies behind the name, only as strong as the words need to read at
  // 4.5 to 1, and the buttons take the glass on which their words read.
  static const _white = Color(0xFFFFFFFF), _deep = Color(0xFF080C2C);

  static double _reads(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return (math.max(x, y) + .05) / (math.min(x, y) + .05);
  }

  double _worst(Color ink, int to, Color Function(Color band) on) => [for (var i = 1; i <= to; i++) _reads(ink, on(sky.bands[i]))].reduce(math.min);

  /// White words on the painting, or ink ones.
  bool get artDark => _worst(_white, 7, (b) => b) >= _worst(_ink, 7, (b) => b);
  Color get onArt => artDark ? _white : _ink;

  /// The shade behind the term's name: the night's colour under white words, the paper's under ink ones.
  Color get shadeColor => artDark ? _deep : _cream;

  /// How strong that shade is: nothing by day and at night.
  double get shade {
    for (var a = 0.0; a < .6; a += .02) {
      if (_worst(onArt, 7, (b) => Color.alphaBlend(shadeColor.withValues(alpha: a), b)) >= 4.5) return a;
    }
    return .6;
  }

  /// The glass of the buttons on the painting: a breath of white under white words where the sky is deep enough for them,
  /// else a milky pane under ink words, which read on any sky.
  bool get pillDark => _worst(_white, 3, (b) => Color.alphaBlend(_white.withValues(alpha: .14), b)) >= 4.5;
  Color get pillInk => pillDark ? _white : _ink;
  Color get pillGlass => _white.withValues(alpha: pillDark ? .14 : .46);
  Color get pillEdge => _white.withValues(alpha: pillDark ? .24 : .7);

  Palette get palette => _HeroPalette(this);

  /// A sheet over the page: the same paper, with the handle in a breath of its ink.
  SheetLook get sheet => (bg: paper, ink: ink, grab: ink.withValues(alpha: .28));

}

/// The paper's colours for everything that asks [Palette]: rows, the seven days, Cheer, the buttons.
class _HeroPalette extends Palette {
  final FrHeroLook k;
  _HeroPalette(this.k) : super(k.dark);
  @override
  Color get bg => k.paper;
  @override
  Color get card => k.dark ? const Color(0xFF1F2328) : const Color(0xFFFFFFFF);
  @override
  Color get label => k.ink;
  @override
  Color get label2 => k.ink.withValues(alpha: .64);
  @override
  Color get label3 => k.ink.withValues(alpha: .4);
  @override
  Color get fill => k.ink.withValues(alpha: k.dark ? .1 : .08);
  @override
  Color get fill2 => k.ink.withValues(alpha: k.dark ? .1 : .08);
  @override
  Color get separator => k.ink.withValues(alpha: .12);
  @override
  Color get link => k.ink;
  @override
  Color get tint => k.ink;
  @override
  Color get onTint => k.paper;
  @override
  bool operator ==(Object o) => o is _HeroPalette && o.k.dark == k.dark;
  @override
  int get hashCode => k.dark.hashCode;
}

/// A sheet of Friends. Over the painting's page it is the page's paper, whatever the phone's own light or dark is (at
/// night the page is dark on a phone kept light, and a grey-white sheet stood over it); everywhere else the phone's own
/// sheet, as before.
Future<T?> frSheet<T>(BuildContext context, WidgetBuilder builder) {
  final k = FrHero.sheets ? FrHero.page : null;
  if (k == null) return showSheet<T>(context, builder);
  return showSheet<T>(context, (c) => FrPaper(look: k, child: PaletteScope(palette: k.palette, child: Builder(builder: builder))), look: k.sheet);
}

/// A round glass button on the painting: "邀请", the three dots, the way back.
class FrHeroPill extends StatelessWidget {
  final FrHeroLook look;
  final String? label, semantics;
  final Widget? child;
  final VoidCallback onTap;
  const FrHeroPill({super.key, required this.look, this.label, this.semantics, this.child, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final ink = look.pillInk;
    return Semantics(
      button: true,
      label: semantics ?? label,
      excludeSemantics: true,
      child: Pressable(
        scale: .97,
        haptic: 'light',
        onTap: onTap,
        child: Glass(
          color: look.pillGlass,
          radius: BorderRadius.circular(22),
          blur: 16,
          edge: look.pillEdge,
          child: Container(
            height: 44,
            width: child != null ? 44 : null,
            padding: EdgeInsets.symmetric(horizontal: child != null ? 0 : 18),
            alignment: Alignment.center,
            child: child ?? Text(label!, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink, letterSpacing: -.2)),
          ),
        ),
      ),
    );
  }
}

/// The painting with the term's name on it: the two characters in brush, the seal, and the pentad beside them.
class FrHeroTop extends StatelessWidget {
  final TermDay day;
  final FrHeroLook look;

  /// How much of the painting shows (the paper covers the rest), and the room the clock and the battery take.
  final double height, top;
  final Widget? leading;
  final List<Widget> actions;
  final VoidCallback? onTerms;

  /// 今夜同辉: the red seal under the term's, coming in once with [litIn] the first time the lit sky is seen.
  final bool lit;
  final Animation<double>? litIn;
  const FrHeroTop({super.key, required this.day, required this.look, required this.height, required this.top, this.leading, this.actions = const [], this.onTerms, this.lit = false, this.litIn});

  @override
  Widget build(BuildContext context) {
    final t = day.term, ink = look.onArt, dark = look.artDark;
    // the name begins under the row of buttons when there is a way back on its side, beside it otherwise
    final markTop = top + (leading != null ? 58.0 : 18.0);
    final shadow = dark ? const [Shadow(color: Color(0x73080C32), blurRadius: 14, offset: Offset(0, 2))] : null;
    Widget seal(String text, {Key? key}) => Container(
          key: key,
          width: 24,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: const Color(0xFFC23A2B), borderRadius: BorderRadius.circular(4), border: Border.all(color: const Color(0x8CFFEBDC), width: 1)),
          child: Text(text, textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: const TextStyle(fontFamily: cnSong, fontSize: 10.5, height: 12 / 10.5, fontWeight: FontWeight.w700, color: Color(0xFFFBEFE3))),
        );
    final mark = Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Column(mainAxisSize: MainAxisSize.min, children: [
        VText(t.zh, key: const ValueKey('frTerm'), step: 60, style: TextStyle(fontFamily: cnBrush, fontSize: 58, color: ink, shadows: shadow)),
        const SizedBox(height: 8),
        seal('节\n气'),
        if (lit) ...[
          const SizedBox(height: 6),
          if (litIn case final a?) FadeTransition(opacity: a, child: seal('同\n辉', key: const ValueKey('frLitSeal'))) else seal('同\n辉', key: const ValueKey('frLitSeal')),
        ],
      ]),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: VText('${houNames[day.hou]} · ${t.hou[day.hou]}', key: const ValueKey('frHou'), step: 14.5, style: TextStyle(fontFamily: cnSong, fontSize: 12, color: ink.withValues(alpha: dark ? .86 : .92))),
      ),
    ]);
    return SizedBox(
      height: height,
      child: Stack(clipBehavior: Clip.hardEdge, children: [
        Positioned.fill(child: ExcludeSemantics(child: TermArt(term: t.k, sky: look.sky, tones: look.tones))),
        Positioned(
          left: 14,
          top: markTop - 6,
          child: Semantics(
            button: onTerms != null,
            label: '${t.zh}，${termDates(day)}。${houNames[day.hou]}：${t.hou[day.hou]}，${t.gloss[day.hou]}${lit ? '。今夜同辉' : ''}',
            hint: onTerms != null ? '看看一年的二十四个节气' : null,
            excludeSemantics: true,
            child: GestureDetector(
              key: const ValueKey('frSign'),
              behavior: HitTestBehavior.opaque,
              onTap: onTerms,
              child: DecoratedBox(
                key: const ValueKey('frShade'),
                // nothing by day and at night; at dusk and dawn just what the words need
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(36),
                  boxShadow: look.shade > 0 ? [BoxShadow(color: look.shadeColor.withValues(alpha: look.shade), blurRadius: 30, spreadRadius: 26)] : null,
                ),
                child: Padding(padding: const EdgeInsets.fromLTRB(4, 6, 10, 8), child: mark),
              ),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          top: top + 6,
          child: Row(children: [
            ?leading,
            const Spacer(),
            for (final (i, a) in actions.indexed) ...[if (i > 0) const SizedBox(width: 8), a],
          ]),
        ),
      ]),
    );
  }
}

/// The paper that comes up over the painting's foot.
class FrHeroSheet extends StatelessWidget {
  final FrHeroLook look;
  final Widget child;
  final double minHeight;
  const FrHeroSheet({super.key, required this.look, required this.child, this.minHeight = 0});
  @override
  Widget build(BuildContext context) => PaletteScope(
        palette: look.palette,
        child: Container(
          key: const ValueKey('frPaper'),
          constraints: BoxConstraints(minHeight: minHeight),
          decoration: BoxDecoration(
            color: look.paper,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(FrHero.radius)),
            // a hair of light along the top of the dark paper, where it leaves the dark land behind it
            border: look.dark ? const Border(top: BorderSide(color: Color(0x1AFFFFFF), width: 1)) : null,
          ),
          child: DefaultTextStyle.merge(style: TextStyle(color: look.ink), child: child),
        ),
      );
}

/// The day's people on the paper, one under the other with a hairline between, and over them what a cheer does: the
/// shooting star from the button to the face, and the tiny stars that stay by a face for the cheers it got today. The
/// faces are found after each layout, since a row with a second line is taller.
class FrHeroRows extends StatefulWidget {
  final List<(String uid, Widget row)> rows;
  final FrFx? fx;
  final Map<String, int> glints;
  final Color line;
  const FrHeroRows({super.key, required this.rows, required this.fx, required this.glints, required this.line});

  /// The rows stand 8 points in, so a face begins 24 points from the paper's side as its name does; a face's middle is
  /// then 35 points from the row's own side (its 16 of padding and half of its 38).
  static const inset = 8.0, face = 35.0;
  @override
  State<FrHeroRows> createState() => _FrHeroRowsState();
}

class _FrHeroRowsState extends State<FrHeroRows> {
  final _box = GlobalKey();
  final _keys = <String, GlobalKey>{};
  Map<String, Offset> _at = const {};

  void _measure() {
    final st = _box.currentContext?.findRenderObject();
    if (!mounted || st is! RenderBox || !st.hasSize) return;
    final at = <String, Offset>{};
    for (final (uid, _) in widget.rows) {
      final r = _keys[uid]?.currentContext?.findRenderObject();
      if (r is! RenderBox || !r.hasSize) continue;
      final o = r.localToGlobal(Offset.zero, ancestor: st);
      at[uid] = Offset(o.dx + FrHeroRows.face, o.dy + r.size.height / 2);
    }
    if (!mapEquals(at, _at)) setState(() => _at = at);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final rows = widget.rows;
    _keys.removeWhere((k, _) => !rows.any((r) => r.$1 == k));
    return Stack(key: _box, clipBehavior: Clip.none, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: FrHeroRows.inset),
        child: Column(children: [
          for (final (i, (uid, row)) in rows.indexed) ...[
            if (i > 0) Padding(padding: const EdgeInsets.only(left: 66, right: 16), child: Container(height: .5, color: widget.line)),
            KeyedSubtree(key: _keys.putIfAbsent(uid, GlobalKey.new), child: row),
          ],
        ]),
      ),
      if (widget.glints.isNotEmpty) Positioned.fill(key: const ValueKey('frGlintsAt'), child: IgnorePointer(child: CustomPaint(key: const ValueKey('frCheerGlints'), painter: CheerGlints(_at, widget.glints, tight: true)))),
      if (widget.fx != null) Positioned.fill(key: const ValueKey('frFlightsAt'), child: CheerFlights(key: const ValueKey('frCheerFlights'), fx: widget.fx!, at: _at)),
    ]);
  }
}

/// Words on the paper that begin at its left side and break into lines of about one length, so no character is left
/// alone on the last one.
class FrHeroLines extends StatelessWidget {
  final String text;
  final TextStyle style;
  const FrHeroLines(this.text, {super.key, required this.style});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final ts = DefaultTextStyle.of(context).style.merge(style), scaler = MediaQuery.textScalerOf(context);
        ({int lines, double w}) at(double w) {
          final p = TextPainter(text: TextSpan(text: text, style: ts), textDirection: Directionality.of(context), textScaler: scaler)..layout(maxWidth: w);
          final r = (lines: p.computeLineMetrics().length, w: p.width);
          p.dispose();
          return r;
        }

        final full = at(box.maxWidth);
        var lo = 0.0, hi = box.maxWidth;
        if (full.lines > 1) {
          // the narrowest width that keeps the number of lines
          for (var i = 0; i < 12; i++) {
            final mid = (lo + hi) / 2;
            if (at(mid).lines > full.lines) {
              lo = mid;
            } else {
              hi = mid;
            }
          }
        }
        return Align(alignment: Alignment.centerLeft, child: SizedBox(width: full.lines > 1 ? hi + 1 : null, child: Text(text, style: style)));
      });
}
