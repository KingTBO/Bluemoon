import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import '../core/avatar.dart' show avatarDefault;
import '../core/core.dart';
import '../core/edition.dart';
import '../core/lunar.dart';
import '../core/ramadan.dart';
import '../core/season.dart' show springDayOf;
import '../native/haptics.dart';
import '../native/health.dart';
import '../native/home_widgets.dart';
import '../state/ram.dart';
import '../state/season.dart';
import '../state/store.dart';
import '../ui/tab_swipe.dart';
import '../ui/fmt.dart';
import '../ui/icons.dart';
import '../ui/ph.dart';
import '../ui/qb_light.dart';
import '../ui/qb_stars.dart' show QbSky;
import '../ui/l10n.dart';
import '../ui/roll.dart';
import '../ui/ruler.dart';
import '../ui/scale_dial.dart';
import '../ui/tile_grid.dart';
import '../ui/body_signs.dart';
import '../ui/papercut.dart';
import '../ui/sheet.dart';
import '../ui/sky.dart' show SkyScope, SkyTheme;
import '../ui/spring_days.dart';
import '../ui/spring_look.dart';
import '../ui/theme.dart';
import '../cloud/cloud.dart' show CloudCfg;
import 'avatar_sheets.dart';
import 'body_cn.dart' show CnBodyLook, cnStagesAhead;
import 'body_sheet.dart' show FuelColors, nowTx, nowSheet;
import 'friends_sheets.dart' show frSignInSheet;
import 'import_sheets.dart';
import 'last_fast_sheet.dart' show stagesPassed, flameSpell;
import 'moons.dart';
import 'ram_eid.dart' show ShawwalCard, ramNightOf, ramNightDay, eidMoon;
import 'today.dart' show TodayScreen, SkyNow;
import 'today_sheets.dart';
import '../ui/platform_look.dart';
import '../core/now.dart';

part 'days_cn.dart';

// Days, built like the web app's renderDays (js/app.js): the total fasted with this month's moon, then the calendar
// (a month at a time, swiped or stepped, with the tapped day's fasts inside the card), the legend, and Average fast.
// Left for later, with the work they belong to: last month's recap (the 1st to the 7th) and the import hint. Ramadan mode shows Moons (moons.dart) instead.

int _now() => Now.ms();
const _spr = Cubic(.2, 1, .3, 1); // the web app's --spr
const _page = Cubic(.22, 1, .36, 1); // the month pager's curve
const _discU = Color(0xFFDDDDE2), _discUDark = Color(0xFF85858B); // --disc-u: the unlit part of a day's disc
const _barEdge = Color(0xFFC99F00); // --bar-edge (light only)
const _night = Color(0xFF0E1430);

const _moEn = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const _moShortEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _moZh = ['一月', '二月', '三月', '四月', '五月', '六月', '七月', '八月', '九月', '十月', '十一月', '十二月'];
const _wdLongEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _wdLongZh = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];

/// "November 2026" / "2026年11月"
String monthName(int y, int m, bool zh) => zh ? '$y年${m + 1}月' : '${_moEn[m]} $y';

/// "Friday, November 27" / "11月27日星期五"
String dayLong(String k, bool zh) {
  final d = keyToDate(k);
  return zh ? '${d.month}月${d.day}日${_wdLongZh[d.weekday - 1]}' : '${_wdLongEn[d.weekday - 1]}, ${_moEn[d.month - 1]} ${d.day}';
}

/// "Nov 17" / "11月17日"
String _mdShort(String k, bool zh) {
  final d = keyToDate(k);
  return zh ? '${d.month}月${d.day}日' : '${_moShortEn[d.month - 1]} ${d.day}';
}

/// Hours as the web app's numTxt: one decimal under 100 (16.5), none from 100 (1,234), with a thousands comma.
String numTxt(double h) {
  final r = h >= 100;
  if (r || h == 0) {
    final s = h.round().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }
  final t = h.toStringAsFixed(1);
  return t.endsWith('.0') && h == h.roundToDouble() ? t : t;
}

/// How far a day's longest fast got toward its goal: an early day's disc is filled that far (the web app's dayPart).
double dayPart(List<Fast>? list) {
  var p = 0.0;
  for (final f in list ?? const <Fast>[]) {
    p = math.max(p, hours(f) / (f.goalH == 0 ? 16 : f.goalH));
  }
  return p.clamp(.08, .92);
}

class DaysScreen extends StatefulWidget {
  final Store store;
  final bool visible;
  final VoidCallback onGoToday;
  const DaysScreen({super.key, required this.store, required this.visible, required this.onGoToday});
  @override
  State<DaysScreen> createState() => DaysState();
}

class DaysState extends State<DaysScreen> with TickerProviderStateMixin {
  Store get s => widget.store;
  late int calY, calM; // the month shown (m is 0-based, as in the web app)
  String? selDay;
  int _ddIn = 0; // the day's detail eases in when a day is tapped
  String avgMode = 'weeks';
  int? avgSel;
  int play = 0; // the total rolls and the moon fills each time Days opens
  final _scroll = ScrollController();
  final _ddKey = GlobalKey();

  // the month pager: the new grid slides in beside the old one, and the card eases to the new height
  late final AnimationController pager = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  int? _oldIdx;
  int _dir = 1;
  double _from = 0; // where the old grid was when it let go (a swipe hands over its distance)
  double _dx = 0; // the finger's pull on the grid
  bool _drag = false;
  double _vx = 0;
  late final AnimationController _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  double _backFrom = 0;
  late final AnimationController barsC = AnimationController(vsync: this, duration: const Duration(milliseconds: 600), value: 1);

  @override
  void initState() {
    super.initState();
    final d = Now.dt();
    calY = d.year;
    calM = d.month - 1;
    if (_cnCal) selDay = dayKey(d.millisecondsSinceEpoch); // 轻伴's new Days always has a day chosen: today, at first
    s.addListener(_changed);
    HealthLink.i.addListener(_changed); // sleep and resting heart rate arrive after Days is drawn
    pager.addStatusListener((st) {
      if (st == AnimationStatus.completed && mounted) setState(() => _oldIdx = null);
    });
    if (widget.visible) _opened();
  }

  @override
  void didUpdateWidget(DaysScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !oldWidget.visible) _opened();
  }

  void _opened() {
    final d = Now.dt();
    HealthLink.i.refresh(); // a fast that just ended gets its sleep and heart rate
    setState(() {
      play++;
      avgSel = null;
      selDay = _cnCal ? dayKey(d.millisecondsSinceEpoch) : null;
      calY = d.year;
      calM = d.month - 1;
      _oldIdx = null;
    });
    if (!_reduce) barsC.forward(from: 0);
  }

  bool get _reduce => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// 轻伴's calendar of 0.317.0 (the large date over a month of dots). In 节后轻断季 the paper calendar with its
  /// lanterns stands in its place, as before.
  bool get _cnCal => newDays && (DaysSeason.on || !s.springLook(_now()));

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    s.removeListener(_changed);
    HealthLink.i.removeListener(_changed);
    pager.dispose();
    _back.dispose();
    barsC.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ---------- months ----------
  /// The first month with a fast, and this month, as y*12+m.
  (int, int) monthRange() {
    final n = Now.dt();
    var first = n.millisecondsSinceEpoch;
    for (final f in s.fasts) {
      first = math.min(first, f.start);
    }
    final d = DateTime.fromMillisecondsSinceEpoch(first);
    return (d.year * 12 + d.month - 1, n.year * 12 + n.month - 1);
  }

  void calGo(int y, int m, int dir, [double x0 = 0]) {
    final idx = calY * 12 + calM;
    if (idx == y * 12 + m) return;
    setState(() {
      if (_cnCal) {
        // the large date goes along: the same day of the new month, and never a day later than today
        final t = dayKey(_now()), dim = DateTime(y, m + 2, 0).day, day = math.min(selDay == null ? 1 : keyToDate(selDay!).day, dim);
        final k = '$y-${(m + 1).toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
        selDay = k.compareTo(t) > 0 && t.startsWith(k.substring(0, 8)) ? t : k;
      } else if (selDay != null && !selDay!.startsWith('$y-${(m + 1).toString().padLeft(2, '0')}')) {
        selDay = null; // leaving its month closes the open day
      }
      _oldIdx = dir == 0 || _reduce ? null : idx;
      _dir = dir;
      _from = x0;
      calY = y;
      calM = m;
      avgSel = null;
    });
    if (_oldIdx != null) pager.forward(from: 0);
  }

  void step(int d) {
    final i = calY * 12 + calM + d, r = monthRange();
    if (i < r.$1 || i > r.$2) return;
    Haptics.play('select');
    calGo(i ~/ 12, i % 12, d);
  }

  // A swipe on the calendar that has no month to go to (left on this month, right on the first one) goes on to the tabs
  // (lib/ui/tab_swipe.dart), so the same finger turns the tab instead. Decided by the finger's first move.
  bool? _hand;

  void _dragStart(DragStartDetails d) {
    if (pager.isAnimating) pager.value = 1;
    _back.stop();
    _drag = true;
    _dx = 0;
    _vx = 0;
    _hand = null;
  }

  void _dragMove(DragUpdateDetails d) {
    if (_hand == true) {
      TabSwipe.of(context)?.move(d.delta.dx);
      return;
    }
    if (_hand == null && d.delta.dx != 0) {
      final ts = TabSwipe.of(context);
      if (ts != null && _blocked(monthRange(), calY * 12 + calM, d.delta.dx)) {
        _hand = true;
        ts.start();
        ts.move(d.delta.dx);
        return;
      }
      _hand = false;
    }
    final r = monthRange(), cur = calY * 12 + calM, mx = _dx + d.delta.dx / (_blocked(r, cur, _dx + d.delta.dx) ? 4 : 1);
    setState(() => _dx = mx);
  }

  bool _blocked((int, int) r, int cur, double mx) => (mx > 0 && cur <= r.$1) || (mx < 0 && cur >= r.$2);

  void _dragEnd(DragEndDetails d) {
    _drag = false;
    if (_hand == true) {
      _hand = null;
      TabSwipe.of(context)?.end(d.velocity.pixelsPerSecond.dx);
      return;
    }
    _vx = d.velocity.pixelsPerSecond.dx / 1000;
    final r = monthRange(), cur = calY * 12 + calM, dir = _dx > 0 ? -1 : 1, tgt = cur + dir;
    final go = (_dx.abs() > 60 || _vx.abs() > .45) && tgt >= r.$1 && tgt <= r.$2;
    if (go) {
      Haptics.play('select');
      final x = _dx;
      _dx = 0;
      calGo(tgt ~/ 12, tgt % 12, dir, x);
    } else {
      _backFrom = _dx;
      _dx = 0;
      if (_reduce) {
        setState(() {});
      } else {
        _back.forward(from: 0);
      }
    }
  }

  // ---------- the day ----------
  void tapDay(String k) {
    Haptics.play('select');
    setState(() {
      selDay = selDay == k && !_cnCal ? null : k; // 轻伴's new calendar always has a day chosen
      _ddIn++;
    });
    if (selDay != null) WidgetsBinding.instance.addPostFrameCallback((_) => _ddShow());
  }

  /// bring the tapped day's detail above the tab bar, and only as far as needed
  void _ddShow() => _showBox(_ddKey.currentContext);

  /// The same for any part of the page that has just opened (a tile).
  void _showBox(BuildContext? cx) {
    final box = cx?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !_scroll.hasClients) return;
    final mq = MediaQuery.of(context), bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
    final limit = mq.size.height - tabBarRoom(mq) - 12, over = bottom - limit;
    if (over > 0) {
      final to = math.min(_scroll.offset + over, _scroll.position.maxScrollExtent);
      _reduce ? _scroll.jumpTo(to) : _scroll.animateTo(to, duration: const Duration(milliseconds: 450), curve: _page);
    }
  }

  void _saved(String endKey) {
    final d = keyToDate(endKey);
    setState(() {
      selDay = endKey;
      calY = d.year;
      calM = d.month - 1;
      _oldIdx = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), mq = MediaQuery.of(context);
    String l(String en, String z) => zh ? z : en;
    final first1 = finished(s.fasts).isEmpty, moons = s.ramMode(TodayScreen.clock());
    if (newDays && !moons) {
      // the page stands on Today's sky (0.332.0), in the sky's own ink; in 节后轻断季 that is the season's paper (0.335.0)
      if (DaysOnSky.at(context, s, _now())) {
        final sp = _OnSkyPalette(SkyScope.of(context));
        return PaletteScope(palette: sp, child: _buildCn(sp, zh, mq));
      }
      // 节后轻断季 with Increase Contrast: the season's ink and red on a plain paper
      if (DaysSeason.at(s, _now())) {
        final sp = _SeasonPalette(pal.dark);
        return PaletteScope(palette: sp, child: _buildCn(sp, zh, mq));
      }
      return _buildCn(pal, zh, mq);
    }
    return ColoredBox(
      color: pal.bg,
      child: SingleChildScrollView(
        key: const ValueKey('daysScroll'),
        controller: _scroll,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: EdgeInsets.fromLTRB(0, math.max(mq.padding.top + 10, 24), 0, 104 + mq.padding.bottom),
        child: DefaultTextStyle(
          style: TextStyle(fontFamily: kFont, fontSize: 17, color: pal.label, letterSpacing: -.2),
          child: moons
              // Ramadan mode: the month of moons stands in for totals, the calendar and the average
              ? MoonsView(key: const ValueKey('moons'), s: s, now: TodayScreen.clock())
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (first1) _firstUse(pal, zh, l) else _totals(pal, zh, l),
            // through Shawwal, for someone who chose the six days (0.196.0)
            if (ShawwalCard.on(s, TodayScreen.clock())) ShawwalCard(s: s, now: TodayScreen.clock()),
            _calendar(pal, zh, l, first1),
            if (!first1) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 8, 32, 6),
                child: Text(l('Average fast', '平均断食时长'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: pal.label2)),
              ),
              _avg(pal, zh, l),
              if (s.impTipOn(_now())) _ImpTip(key: const ValueKey('impTip'), s: s),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _group(Palette pal, Widget child, {Key? key, EdgeInsets padding = EdgeInsets.zero, Color? color, Color? edge}) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Container(
          key: key,
          padding: padding,
          clipBehavior: Clip.antiAlias,
          foregroundDecoration: edge == null || edge.a == 0
              ? null
              : BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: edge, width: .5)),
          decoration: BoxDecoration(color: color ?? pal.card, borderRadius: BorderRadius.circular(14)),
          child: child,
        ),
      );

  // ---------- before the first fast: a made-up week, marked Example ----------
  Widget _firstUse(Palette pal, bool zh, String Function(String, String) l) {
    final wd = zh ? ['一', '二', '三', '四', '五', '六', '日'] : ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    const k = ['full', 'full', 'part', 'full', 'full', 'none', 'none'];
    final du = pal.dark ? _discUDark : _discU;
    return _group(
      pal,
      key: const ValueKey('firstUse'),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ExcludeSemantics(
          child: Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
            decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(999)),
                child: Text(l('Example', '示例'), style: TextStyle(fontSize: 11, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: .22, color: pal.label2)),
              ),
              Opacity(
                opacity: .75,
                child: Row(children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Column(children: [
                        Text(wd[i], style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: pal.label2)),
                        const SizedBox(height: 6),
                        SizedBox.square(
                          dimension: MediaQuery.sizeOf(context).width <= 350 ? 26 : 30,
                          child: CustomPaint(
                            // 轻伴's new Days draws its days as ink dots
                            painter: newDays
                                ? DayDot(k[i] == 'full' ? 'done' : (k[i] == 'part' ? 'early' : 'none'), part: .6, ink: pal.label, onInk: pal.card, soft: _CnInk(pal).soft, warm: pal.label, dim: pal.label2, pad: 1)
                                : DayDisc(
                                    k[i] == 'full' ? 1 : (k[i] == 'part' ? .6 : 0),
                                    tint: pal.tint,
                                    unlit: k[i] == 'none' ? const Color(0x00000000) : du,
                                    ring: k[i] == 'none' ? pal.label3 : null,
                                  ),
                          ),
                        ),
                      ]),
                    ),
                ]),
              ),
            ]),
          ),
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 232), // 28ch, like the web app
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Balanced(l('Fasts you finish show up here as filled days.', '完成的断食，会在这里显示成实心的一天。'),
                  style: TextStyle(fontSize: 15, height: 1.4, color: pal.label2)),
            ),
          ),
        ),
        // the way to Today's Start, only while no fast runs: once the first fast has begun it has nothing to do
        // (Tengbo, 2026-12-11: "开始断食了 … 就不应该再出现 这个开始断食的按键了 有点多余了")
        if (s.cur == null)
          Pressable(
            key: const ValueKey('goToday'),
            scale: .97,
            onTap: widget.onGoToday,
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(999)),
              child: Text(l('Start a fast', '开始断食'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: pal.label)),
            ),
          ),
        // only while nothing is logged at all: bring the old fasts over instead
        if (s.fasts.isEmpty && !isChina)
          Pressable(
            key: const ValueKey('daysImport'),
            scale: .97,
            onTap: () => importSheet(context, s),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              child: Text(l('Bring your past fasts', '导入以前的断食记录'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: pal.label2)),
            ),
          ),
      ]),
    );
  }

  // ---------- Total fasted with its two numbers, then this month: the moon and the days fasted ----------
  // (Tengbo picked "B1", 2026-12-01: every number has its own label and room; all time above the line, this month below.
  // The streak that stood beside the month, and opened Your streak, is gone: it repeated Today's streak card, so
  // the row is plain text now. Tengbo, 2026-12-01.)
  /// "Ramadan 1448 · 27 days kept, 2 to make up": the latest real Ramadan with a kept day, or null.
  String? _ramLine(bool zh) {
    final rf = s.fasts.where((f) => f.plan == 'ramadan' && f.end != null).toList();
    if (rf.isEmpty) return null;
    final last = rf.map((f) => f.end!).reduce(math.max);
    final ss = ramadanSeason(dayKey(last), s.ramAdj);
    if (ss == null) return null;
    final c = s.ramTally(ss), y = s.ramYear(ss.cal);
    final name = y == null ? (zh ? '斋月' : 'Ramadan') : (zh ? '$y 年斋月' : 'Ramadan $y');
    if (zh) return '$name · 守斋 ${c.kept} 天${c.owe > 0 ? '，待补 ${c.owe} 天' : ''}';
    return '$name · ${c.kept} ${c.kept == 1 ? 'day' : 'days'} kept${c.owe > 0 ? ', ${c.owe} to make up' : ''}';
  }

  Widget _totals(Palette pal, bool zh, String Function(String, String) l) {
    final now = _now(), t = totals(everyday(s.fasts)), d = Now.dt(), since = DateTime.fromMillisecondsSinceEpoch(t.since);
    final care = s.care;
    // Ramadan and sunset fasts are counted apart (Tengbo, 2026-12-10): the totals say so, and the last Ramadan has its own line
    final apart = s.fasts.any((f) => f.plan == 'ramadan' || f.plan == 'sunna');
    final rl = care ? null : _ramLine(zh);
    // Care mode counts the days plainly; otherwise a cheat day or a free day is not a day fasted
    final r = care ? monthRecap(everyday(s.fasts), d.year, d.month - 1) : monthRecap(everyday(s.fasts), d.year, d.month - 1, s.flex.used, s.freeKeys(now));
    final days = (r['days'] as List).cast<String>(), n = days.where((x) => x == 'done' || x == 'early').length;
    final big = TextStyle(fontSize: 48, height: 1.05, fontWeight: FontWeight.w700, letterSpacing: -.96, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]);
    final cap = TextStyle(fontSize: 13, height: 1.3, color: pal.label2);
    final val = TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w700, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]);
    Widget stat(String key, String label, String v, String? unit) => Expanded(
          child: Column(key: ValueKey(key), crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: cap),
            const SizedBox(height: 2),
            Text.rich(
              TextSpan(text: v, children: [if (unit != null) TextSpan(text: unit, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: pal.label2))]),
              maxLines: 1,
              style: val,
            ),
          ]),
        );
    final month = zh ? '${d.month}月' : _moEn[d.month - 1];
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 68),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          KeyedSubtree(key: const ValueKey('monthMoon'), child: _MonthMoon(p: n / days.length, play: play)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(month, key: const ValueKey('monthName'), style: TextStyle(fontSize: 15, height: 1.3, fontWeight: FontWeight.w600, color: pal.label)),
              Text(l('$n of ${days.length} days fasted', '已断食 $n / ${days.length} 天'), key: const ValueKey('monthDays'), style: cap),
            ]),
          ),
        ]),
      ),
    );
    return _group(
      pal,
      key: const ValueKey('daysTotals'),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l('Total fasted', '累计断食'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: pal.label2)),
            const SizedBox(height: 2),
            Semantics(
              label: '${numTxt(t.hours)} ${l('hours', '小时')}',
              excludeSemantics: true,
              child: Wrap(crossAxisAlignment: WrapCrossAlignment.end, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Roll(key: const ValueKey('totN'), text: numTxt(t.hours), play: play, style: big)),
                Padding(
                  padding: const EdgeInsets.only(left: 8, bottom: 5),
                  child: Text(l('hours', '小时'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: pal.label2)),
                ),
              ]),
            ),
            const SizedBox(height: 2),
            Text(
              '${zh ? '自 ${monthName(since.year, since.month - 1, true)} 起' : 'Since ${monthName(since.year, since.month - 1, false)}'}${apart ? l(' · everyday fasts', ' · 日常断食') : ''}',
              key: const ValueKey('totSince'),
              style: TextStyle(fontSize: 15, color: pal.label2),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stat('stFasts', zh ? '断食次数' : (t.n == 1 ? 'Fast' : 'Fasts'), '${t.n}', null),
            const SizedBox(width: 12),
            stat('stAvg', l('Average fast', '平均时长'), numTxt(t.avg), l(' h', ' 小时')),
          ]),
        ),
        if (rl != null) ...[
          Padding(padding: const EdgeInsets.only(left: 16), child: Container(height: .5, color: pal.separator)),
          ConstrainedBox(
            key: const ValueKey('ramLine'),
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(color: ramNightOf(pal), shape: BoxShape.circle),
                  child: const Icon(CupertinoIcons.moon_fill, size: 13, color: eidMoon),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(rl, style: TextStyle(fontSize: 15, height: 1.3, color: pal.label))),
              ]),
            ),
          ),
        ],
        Padding(padding: const EdgeInsets.only(left: 16), child: Container(height: .5, color: pal.separator)),
        Semantics(
          key: const ValueKey('monthRow'),
          excludeSemantics: true,
          label: [month, l('$n of ${days.length} days fasted', '已断食 $n / ${days.length} 天')].join(zh ? '，' : ', '),
          child: row,
        ),
      ]),
    );
  }

  /// 轻伴's 节后轻断季 on Days: the calendar on paper under a red 黄历 header, lanterns on the season's days.
  SpringDays? _spring(Palette pal) => s.springLook(_now()) ? SpringDays(SpringColors(pal.dark)) : null;

  /// Whether the month [y]/[m] (0-based) has a day of the season.
  bool _springMonth(int y, int m) {
    final dim = DateTime(y, m + 2, 0).day;
    for (var d = 1; d <= dim; d++) {
      if (springDayOf('$y-${(m + 1).toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}', preview: s.springPreview) != null) return true;
    }
    return false;
  }

  Widget _calendar(Palette pal, bool zh, String Function(String, String) l, bool first1) {
    final r = monthRange(), cur = calY * 12 + calM, canPrev = cur > r.$1, canNext = cur < r.$2, many = r.$1 < r.$2;
    final sp = _spring(pal), ink = sp?.title ?? pal.link;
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
                  child: LineIcon(prev ? 'M12.5 1.5 5.5 9l7 7.5' : 'M5.5 1.5 12.5 9l-7 7.5', size: 18, box: 18, stroke: 2, color: ink),
                ),
              ),
            ),
          ),
        );
    // 轻伴: the month in 宋体 over the year and its 农历 (Tengbo, 2026-12-10: the season's 黄历 header without its red,
    // "普通版的也可以做这个样子 就是没有这个颜色而已").
    final Widget title = isChina
        ? Semantics(
            label: '${monthName(calY, calM, zh)}，${lunarMonthLine(calY, calM).split(' · ').last}',
            excludeSemantics: true,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(cnMonthTitle(calM),
                  key: const ValueKey('calTitle'),
                  style: TextStyle(fontFamily: 'QingbanSong', fontSize: 26, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: sp == null ? 0 : 4, color: sp?.title ?? pal.label)),
              const SizedBox(height: 2),
              Text(lunarMonthLine(calY, calM),
                  key: const ValueKey('calLunar'),
                  style: TextStyle(fontSize: 13, height: 1.2, letterSpacing: 1, color: sp?.sub ?? pal.label2, fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
          )
        : Text(monthName(calY, calM, zh), key: const ValueKey('calTitle'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: pal.label));
    final headRow = Row(children: [
        arrow(true, canPrev),
        Expanded(
          child: Center(
            child: many
                ? Semantics(
                    button: true,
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
                          LineIcon('M1.5 3.75 6 8.25l4.5-4.5', size: 12, box: 12, stroke: 2, color: ink),
                        ]),
                      ),
                    ),
                  )
                : title,
          ),
        ),
        arrow(false, canNext),
      ]);
    final head = Padding(padding: const EdgeInsets.only(bottom: 6), child: headRow);
    final narrow = MediaQuery.sizeOf(context).width <= 350, side = narrow ? 8.0 : 16.0;
    return _group(
      pal,
      key: const ValueKey('calCard'),
      color: sp?.card,
      edge: sp?.edge,
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Opacity(
          opacity: first1 ? .5 : 1,
          child: sp == null
              ? Padding(
                  padding: EdgeInsets.fromLTRB(side, 14, side, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [head, _pager(pal, zh, narrow)]),
                )
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SpringMonthHead(look: sp, child: headRow),
                  Padding(padding: EdgeInsets.fromLTRB(side, 0, side, 12), child: _pager(pal, zh, narrow)),
                ]),
        ),
        if (selDay != null) _dayDetail(pal, zh, l),
        if (sp != null && _springMonth(calY, calM)) _springLine(sp),
        if (!first1) _legend(pal, l),
      ]),
    );
  }

  /// Both grids are drawn once; only where they sit and how strongly they show changes while they move.
  Widget _pager(Palette pal, bool zh, bool narrow) {
    final cur = calY * 12 + calM, old = _oldIdx;
    final now = RepaintBoundary(key: ValueKey('grid-$cur'), child: _grid(cur ~/ 12, cur % 12, pal, zh, narrow));
    final was = old == null ? null : RepaintBoundary(key: ValueKey('grid-$old'), child: _grid(old ~/ 12, old % 12, pal, zh, narrow));
    return GestureDetector(
      key: const ValueKey('calGrid'),
      onHorizontalDragStart: _dragStart,
      onHorizontalDragUpdate: _dragMove,
      onHorizontalDragEnd: _dragEnd,
      onHorizontalDragCancel: () {
        if (_hand == true) TabSwipe.of(context)?.end(0);
        _hand = null;
      },
      child: ClipRect(
        child: AnimatedSize(
          duration: _reduce ? const Duration(microseconds: 1) : const Duration(milliseconds: 520), // never zero: AnimatedSize would re-lay itself out mid-layout
          curve: _page,
          alignment: Alignment.topCenter,
          child: LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth;
            return AnimatedBuilder(
              animation: Listenable.merge([pager, _back]),
              builder: (context, _) {
                if (was == null) {
                  // following the finger, or springing back after a short pull
                  final x = _drag ? _dx : (_back.isAnimating ? _backFrom * (1 - _page.transform(_back.value)) : 0.0);
                  return Transform.translate(offset: Offset(x, 0), child: Opacity(opacity: 1 - math.min(x.abs() / 260, .5), child: now));
                }
                final k = _page.transform(pager.value);
                final oX = _from + (-_dir * w * .5 - _from) * k, oO = math.max(.5, 1 - _from.abs() / 260) * (1 - k);
                final nX = (_dir * w * .5 + _from) * (1 - k);
                return Stack(children: [
                  Transform.translate(offset: Offset(nX, 0), child: Opacity(opacity: k, child: now)),
                  Positioned(left: 0, right: 0, top: 0, child: IgnorePointer(child: Transform.translate(offset: Offset(oX, 0), child: Opacity(opacity: oO.clamp(0.0, 1.0), child: was)))),
                ]);
              },
            );
          }),
        ),
      ),
    );
  }

  /// A date's disc with its 农历 line under it (轻伴); without one, the disc alone, centred as before.
  static Widget _withLunar(({String text, bool red})? lu, Palette pal, Widget disc) {
    if (lu == null) return Center(child: disc);
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      disc,
      const SizedBox(height: 5), // clear of today's ring and the selected day's ring
      Text(lu.text,
          key: const ValueKey('lunar'),
          maxLines: 1,
          overflow: TextOverflow.visible,
          softWrap: false,
          textScaler: TextScaler.noScaling, // the date above carries the size; this line is a small mark under it
          style: TextStyle(
            fontSize: 9.5,
            height: 11 / 9.5,
            fontWeight: lu.red ? FontWeight.w600 : FontWeight.w400,
            color: lu.red ? (pal.dark ? const Color(0xFFFF7A6E) : const Color(0xFFB7312C)) : pal.label2,
          )),
    ]);
  }

  Widget _grid(int y, int m, Palette pal, bool zh, bool narrow) {
    if (_cnCal) return _gridCn(y, m, pal, zh, narrow);
    final wd = zh ? ['一', '二', '三', '四', '五', '六', '日'] : ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final t = dayKey(_now()), lead = (DateTime(y, m + 1, 1).weekday + 6) % 7, dim = DateTime(y, m + 2, 0).day;
    final offK = s.freeKeys(_now()), fm = fastDays(s.fasts), du = pal.dark ? _discUDark : _discU, ds = narrow ? 34.0 : 36.0;
    // 轻伴 writes the 农历 day under each date, all year (Tengbo, 2026-12-10): festivals and 节气 in seal red.
    final lunar = isChina, cellH = lunar ? 54.0 : 44.0, sp = _spring(pal);
    final cells = <Widget>[
      for (final w in wd)
        Center(child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(w, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: pal.label2)))),
      for (var i = 0; i < lead; i++) SizedBox(height: cellH),
    ];
    for (var d = 1; d <= dim; d++) {
      final k = '$y-${(m + 1).toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
      final st = dayStatus(k, s.fasts, s.flex.used, offK), fut = k.compareTo(t) > 0, sel = k == selDay, today = k == t;
      final full = st == 'done', early = st == 'early';
      // a day kept only by Ramadan (or a sunset fast after it) is night blue, never an everyday goal (Tengbo picked
      // "B · Night-blue days", 2026-12-10)
      final night = full && ramNightDay(fm[k]);
      final lu = lunar ? lunarLabel(k) : null;
      final lbl = '${dayLong(k, zh)}${lu == null ? '' : '，${lu.red ? lu.text : '农历${lunarOf(k)!.name}'}'}${switch (st) {
        'done' => night ? (zh ? '，斋月守斋' : ', Ramadan fast kept') : (zh ? '，已完成' : ', fast done'),
        'flex' => zh ? '，弹性日' : ', cheat day',
        'off' => zh ? '，休息' : ', time off',
        'early' => zh ? '，提前结束' : ', ended early',
        _ => '',
      }}';
      // a day of 节后轻断季: a lantern, lit by any fast that ended that day
      final lamp = sp != null && springDayOf(k, preview: s.springPreview) != null;
      cells.add(Semantics(
        button: true,
        selected: sel,
        label: lamp ? '$lbl${full || early ? '，灯已点亮' : ''}' : lbl,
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
                  state: full || early ? LampState.lit : (today ? LampState.today : (fut ? LampState.future : LampState.pale)),
                )
              : SizedBox(
            height: cellH,
            child: _withLunar(
              lu,
              pal,
              SizedBox.square(
                dimension: ds,
                child: CustomPaint(
                  painter: DayDisc(
                    full ? 1 : (early ? dayPart(fm[k]) : 0),
                    tint: night ? ramNightOf(pal) : pal.tint,
                    unlit: early ? du : (sel ? pal.fill2 : const Color(0x00000000)),
                    dash: st == 'flex' ? pal.label2 : null,
                    dots: st == 'off' ? pal.label2 : null,
                    halo: sel ? pal.label : (today ? pal.label : null),
                    haloW: sel ? 2 : 1.5,
                    gap: pal.card,
                  ),
                  child: Center(
                    child: Text('$d',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: full || early ? FontWeight.w600 : FontWeight.w500,
                          color: night ? eidMoon : (full || early ? pal.onTint : (fut ? pal.label2 : pal.label)),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        )),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
    }
    final rows = <Widget>[];
    for (var i = 0; i < cells.length; i += 7) {
      rows.add(Padding(
        padding: EdgeInsets.only(top: i == 0 ? 0 : 2),
        child: Row(children: [for (var j = i; j < i + 7; j++) Expanded(child: j < cells.length ? cells[j] : const SizedBox())]),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }

  /// Under a month with season days: the plum mark, the season's name and "断食一天，点亮一盏灯".
  Widget _springLine(SpringDays sp) => Padding(
        key: const ValueKey('springLine'),
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
        child: Row(children: [
          PaperCut(CutArt.plum, color: sp.c.cut, size: 20),
          const SizedBox(width: 8),
          Text('节后轻断季', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: sp.c.red)),
          const SizedBox(width: 8),
          Flexible(child: Text('断食一天，点亮一盏灯', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: sp.c.label2))),
        ]),
      );

  // ---------- the tapped day, inside the card under the grid ----------
  /// Today while a fast runs (0.321.1; Tengbo, 2026-12-27: "在这一天还没有到来的时候 就让用户去选择 补记断食 就现在我正在断食呢
  /// 我觉得不合理啊"): nothing was forgotten, so the day says that the fast is running and offers nothing to add.
  String _runNote(String Function(String, String) l) => l('Fasting now. It’s logged when it ends.', '正在断食，结束后会自动记下来。');

  Widget _dayDetail(Palette pal, bool zh, String Function(String, String) l) {
    final k = selDay!, t = dayKey(_now()), now = _now();
    final list = [...(fastDays(s.fasts)[k] ?? const <Fast>[])]..sort((a, b) => a.end!.compareTo(b.end!));
    final fl = s.flex.used.contains(k), none = list.isEmpty && !fl;
    final du = pal.dark ? _discUDark : _discU;
    final cur = s.cur, run = k == t && cur != null;
    final canCheat = !s.care && flexBlock(k, flex: s.flex, fasts: s.fasts, off: s.off, free: s.bdays(now), cur: cur == null ? null : Fast(start: cur.start, goalH: cur.goalH), now: now).isEmpty;
    Widget pill(String key, String txt, VoidCallback? onTap, {double h = 44, double pad = 16}) {
      final box = Container(
        constraints: BoxConstraints(minHeight: h),
        padding: EdgeInsets.symmetric(horizontal: pad),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(999), boxShadow: [BoxShadow(color: pal.separator, spreadRadius: .5)]),
        child: Text(txt, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: pal.label)),
      );
      return onTap == null ? box : Pressable(key: ValueKey(key), scale: .96, onTap: onTap, child: box);
    }

    Widget row(String key, Widget disc, String title, String sub, VoidCallback? onTap) {
      final r = ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(children: [
          SizedBox.square(dimension: 32, child: disc),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: TextStyle(fontSize: 17, height: 1.25, fontWeight: FontWeight.w600, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()])),
              Text(sub, style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2)),
            ]),
          ),
          if (onTap != null) ...[const SizedBox(width: 12), pill('', l('Edit', '编辑'), null, h: 36, pad: 14)],
        ]),
      );
      return Padding(key: ValueKey(key), padding: const EdgeInsets.only(top: 6), child: onTap == null ? r : Pressable(onTap: onTap, child: r));
    }

    final feelTx = {'easy': ['easy', '轻松'], 'ok': ['okay', '还行'], 'hard': ['hard', '有点难']};
    final kids = <Widget>[
      Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, runSpacing: 2, children: [
        Text(dayLong(k, zh), style: TextStyle(fontSize: 13, height: 1.35, fontWeight: FontWeight.w500, color: pal.label2)),
        if (none)
          Text(k.compareTo(t) > 0 ? l('Nothing here yet', '这天还没有记录') : (run ? _runNote(l) : (s.bdays(now).contains(k) ? l('Your birthday, a free day', '你的生日，自由日') : l('Nothing logged', '没有记录'))), key: const ValueKey('dayNote'), style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2)),
      ]),
      if (none && k.compareTo(t) <= 0 && !run)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            pill('addDay', l('Add a fast', '补记断食'), () => fastSheet(context, s, null, addKey: k, onSaved: _saved, days: true)),
            if (canCheat) pill('cheatDay', l('Use a cheat day', '使用弹性日'), () => cheatSheet(context, s, null, k)),
          ]),
        ),
      for (final f in list)
        () {
          final h = hours(f), dn = isDone(f), over = h - f.goalH, fe = feelOf(f);
          final parts = <String>[
            '${clockMs(f.start)} → ${clockMs(f.end!)}',
            dn ? l('goal reached', '达成目标') : l('ended early', '提前结束'),
            if (dn && over >= 1 / 60) zh ? '多 ${durTxt(over, true)}' : '+${durTxt(over, false)}',
            if (fe != null) zh ? '感觉${feelTx[fe]![1]}' : 'felt ${feelTx[fe]![0]}',
          ];
          // Apple Health / Health Connect, when Me turned it on: "slept 6h 40m · resting heart rate 58" (lib/native/health.dart)
          final hl = HealthLink.i.lineFor(f, zh);
          return row('dd-${f.id}', CustomPaint(painter: DayDisc(dn ? 1 : dayPart([f]), tint: pal.tint, unlit: du)), durTxt(h, zh),
              hl == null ? parts.join(' · ') : '${parts.join(' · ')}\n$hl', () => fastSheet(context, s, f, onSaved: _saved, days: true));
        }(),
      if (fl)
        row('dd-flex', CustomPaint(painter: DayDisc(0, tint: pal.tint, unlit: const Color(0x00000000), dash: pal.label2)), l('Cheat day', '弹性日'),
            l('Your streak holds, and doesn’t grow.', '连续记录保持不变，但不增加。'), null),
    ];
    return TweenAnimationBuilder<double>(
      key: ValueKey('dd-$k-$_ddIn'),
      tween: Tween(begin: _reduce ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: _page,
      builder: (context, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, -6 * (1 - v)), child: child)),
      child: Container(
        key: _ddKey,
        margin: const EdgeInsets.fromLTRB(12, 2, 12, 12),
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 12),
        decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: kids),
      ),
    );
  }

  Widget _legend(Palette pal, String Function(String, String) l) {
    final du = pal.dark ? _discUDark : _discU;
    Widget item(String txt, CustomPainter p) => Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox.square(dimension: 10, child: CustomPaint(painter: p)),
          const SizedBox(width: 5),
          Text(txt, style: TextStyle(fontSize: 12, color: pal.label2)),
        ]);
    return Padding(
      key: const ValueKey('legend'),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      child: Wrap(spacing: 14, runSpacing: 6, children: [
        item(l('Goal reached', '达成目标'), DayDisc(1, tint: pal.tint, unlit: du)),
        item(l('Ended early', '提前结束'), DayDisc(.6, tint: pal.tint, unlit: du)),
        if (s.fasts.any((f) => f.plan == 'ramadan' || f.plan == 'sunna')) item(l('Ramadan', '斋月'), DayDisc(1, tint: ramNightOf(pal), unlit: du)),
        if (!s.care) item(l('Cheat day', '弹性日'), DayDisc(0, tint: pal.tint, unlit: const Color(0x00000000), dash: pal.label2)),
        item(l('Time off', '休息'), DayDisc(0, tint: pal.tint, unlit: const Color(0x00000000), dots: pal.label2)),
      ]),
    );
  }

  // ---------- the month and year picker ----------
  void _pickMonth(bool zh) {
    Haptics.play('select');
    var pickY = calY;
    // in 节后轻断季 轻伴's picker wears the page's paper and ink, light or dark as the page is
    final season = newDays && DaysSeason.at(s, _now()) ? _SeasonPalette(DaysOnSky.at(context, s, _now()) ? SkyScope.of(context).dark : Palette.of(context).dark) : null;
    showFloat(context, palette: season, (c) {
      final picker = StatefulBuilder(builder: (c, set) {
        final pal = Palette.of(c), r = monthRange(), y0 = r.$1 ~/ 12, y1 = r.$2 ~/ 12;
        String l(String en, String z) => zh ? z : en;
        void go(int y, int m) {
          final i = y * 12 + m, cur = calY * 12 + calM;
          Navigator.of(c).pop();
          calGo(y, m, i < cur ? -1 : (i > cur ? 1 : 0));
        }

        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SheetHead(l('Go to a month', '跳到某个月'), lede: y1 > y0 ? null : '$pickY', close: false),
          if (y1 > y0)
            SizedBox(
              height: 58,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                children: [
                  for (var y = y1; y >= y0; y--)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Pressable(
                        key: ValueKey('pickY-$y'),
                        scale: .96,
                        onTap: () => set(() => pickY = y),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: y == pickY ? pal.tint : pal.fill, borderRadius: BorderRadius.circular(999)),
                          child: Text('$y', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: y == pickY ? pal.onTint : pal.label)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
            child: LayoutBuilder(builder: (c, box) {
              final w = (box.maxWidth - 16) / 3;
              return Wrap(spacing: 8, runSpacing: 8, children: [
                for (var m = 0; m < 12; m++)
                  () {
                    final idx = pickY * 12 + m, ok = idx >= r.$1 && idx <= r.$2, on = pickY == calY && m == calM;
                    return Opacity(
                      opacity: ok ? 1 : .3,
                      child: GestureDetector(
                        key: ValueKey('pickM-$m'),
                        onTap: ok ? () => go(pickY, m) : null,
                        child: Container(
                          width: w,
                          constraints: const BoxConstraints(minHeight: 48),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: on ? pal.tint : pal.fill, borderRadius: BorderRadius.circular(14)),
                          // just the month's name: a dot for months with fasts said nothing to anyone who fasts every month
                          // (Tengbo, 2026-11-29); the calendar itself shows the fasts
                          child: Text(zh ? _moZh[m] : _moShortEn[m], style: TextStyle(fontSize: 16, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? pal.onTint : pal.label)),
                        ),
                      ),
                    );
                  }(),
              ]);
            }),
          ),
          Btn(l('This month', '本月'), key: const ValueKey('pickThis'), sec: true, onTap: () {
            final n = Now.dt();
            go(n.year, n.month - 1);
          }),
          Btn(l('Done', '完成'), key: const ValueKey('pickDone'), onTap: () => Navigator.of(c).pop()),
        ]);
      });
      // 轻伴's new Days is ink where the yellow was, and so is its month picker
      return newDays && season == null ? PaletteScope(palette: _InkPalette(Palette.of(c).dark), child: picker) : picker;
    });
  }

  // ---------- Average fast: weeks of this month, or the last six months ----------
  ({String mode, List<({int n, double h, String lab, String full, bool cur})> bars}) avgData(bool zh) {
    final now = Now.dt(), nowI = now.year * 12 + now.month - 1, viewI = calY * 12 + calM;
    if (avgMode == 'months') {
      final endI = viewI < nowI - 5 ? viewI : nowI;
      final d = monthAvgs(everyday(s.fasts), endI ~/ 12, endI % 12, 6);
      return (
        mode: 'months',
        bars: [
          for (final x in d)
            (
              n: x['n'] as int,
              h: (x['h'] as num).toDouble(),
              lab: zh ? '${(x['m'] as int) + 1}月' : _moShortEn[x['m'] as int],
              full: monthName(x['y'] as int, x['m'] as int, zh),
              cur: (x['y'] as int) * 12 + (x['m'] as int) == viewI,
            ),
        ],
      );
    }
    final w = weekAvgs(everyday(s.fasts), calY, calM);
    return (
      mode: 'weeks',
      bars: [
        for (final x in w)
          () {
            final a = keyToDate(x['s'] as String), e = keyToDate(x['e'] as String);
            return (
              n: x['n'] as int,
              h: (x['h'] as num).toDouble(),
              lab: zh ? '${a.month}/${a.day}' : '${_moShortEn[a.month - 1]} ${a.day}',
              full: x['s'] == x['e'] ? _mdShort(x['s'] as String, zh) : '${_mdShort(x['s'] as String, zh)}–${zh ? '${e.day}日' : '${e.day}'}',
              cur: false,
            );
          }(),
      ],
    );
  }

  Widget _avg(Palette pal, bool zh, String Function(String, String) l) {
    final d = avgData(zh), bars = d.bars, n = bars.length;
    var sel = avgSel ?? -1;
    if (sel < 0 || sel >= n) {
      sel = -1;
      for (var i = n - 1; i >= 0; i--) {
        if (d.mode == 'months' ? bars[i].cur : bars[i].n > 0) {
          sel = i;
          break;
        }
      }
      if (sel < 0) {
        for (var i = n - 1; i >= 0; i--) {
          if (bars[i].n > 0) {
            sel = i;
            break;
          }
        }
      }
    }
    var tot = 0.0, cnt = 0;
    for (final b in bars) {
      tot += b.h * b.n;
      cnt += b.n;
    }
    final sb = sel >= 0 ? bars[sel] : null;
    return _group(
      pal,
      key: const ValueKey('avgCard'),
      padding: const EdgeInsets.only(top: 12),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Seg(
            key: const ValueKey('avgSeg'),
            labels: [l('Weeks', '按周'), l('Months', '按月')],
            selected: avgMode == 'weeks' ? 0 : 1,
            onTap: (i) {
              final m = i == 0 ? 'weeks' : 'months';
              if (m == avgMode) return;
              Haptics.play('select');
              setState(() {
                avgMode = m;
                avgSel = null;
              });
              if (!_reduce) barsC.forward(from: 0);
            },
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(
                TextSpan(text: sb != null && sb.n > 0 ? numTxt(sb.h) : '–', children: [
                  TextSpan(text: ' ${l('h per fast', '小时 / 次')}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: pal.label2)),
                ]),
                key: const ValueKey('avgNum'),
                style: TextStyle(fontSize: 28, height: 1.1, fontWeight: FontWeight.w700, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  // a chosen bar always names its week or month, also when it has no fasts yet (this month on the 1st)
                  sb != null
                      ? '${sb.full} · ${sb.n} ${zh ? '次断食' : (sb.n == 1 ? 'fast' : 'fasts')}'
                      : (d.mode == 'weeks' ? l('No fasts this month', '这个月还没有断食') : l('No fasts yet', '还没有断食')),
                  style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2),
                ),
              ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: AspectRatio(
            aspectRatio: 320 / 196,
            child: LayoutBuilder(builder: (context, box) {
              final sx = box.maxWidth / 320;
              return GestureDetector(
                key: const ValueKey('avgPlot'),
                behavior: HitTestBehavior.opaque,
                onTapUp: (e) {
                  final x = e.localPosition.dx / sx, col = (320 - 34 - 6) / n, i = ((x - 34) / col).floor();
                  if (i < 0 || i >= n) return;
                  Haptics.play('select');
                  setState(() => avgSel = i);
                },
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: barsC,
                    builder: (context, _) => CustomPaint(
                      size: Size.infinite,
                      painter: _AvgPainter(
                        bars: [for (final b in bars) (n: b.n, h: b.h, lab: b.lab)],
                        sel: sel,
                        avg: cnt > 0 ? tot / cnt : 0,
                        grow: _spr.transform(barsC.value),
                        pal: pal,
                        zh: zh,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        // the key: the dashed line is the average of the bars shown; the moon on each bar counts its fasts
        if (cnt > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Wrap(key: const ValueKey('avgKey'), alignment: WrapAlignment.spaceBetween, spacing: 12, runSpacing: 6, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: 18, height: 2, child: CustomPaint(painter: _Dash(pal.label2))),
                const SizedBox(width: 6),
                Text(
                  '${d.mode == 'weeks' ? l('Weekly average ', '每周平均 ') : l('Monthly average ', '每月平均 ')}${numTxt(tot / cnt)} ${l('h', '小时')}',
                  key: const ValueKey('avgLine'),
                  style: TextStyle(fontSize: 12, color: pal.label2),
                ),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: 14, height: 14, child: CustomPaint(painter: _Moon(pal.dark))),
                const SizedBox(width: 6),
                Text(
                  zh ? '共 $cnt 次断食' : '$cnt ${cnt == 1 ? 'fast' : 'fasts'} in all',
                  key: const ValueKey('avgCount'),
                  style: TextStyle(fontSize: 12, color: pal.label2),
                ),
              ]),
            ]),
          )
        else
          const SizedBox(height: 16),
      ]),
    );
  }
}

/// A day's disc: the tint filled counter-clockwise from 12 o'clock as far as [p] (full at 1), over the unlit colour;
/// a dashed ring for a cheat day, a dotted one for time off, and the ring around today or the chosen day.
class DayDisc extends CustomPainter {
  final double p;
  final Color tint, unlit;
  final Color? ring, dash, dots, halo, gap;
  final double haloW;
  DayDisc(this.p, {required this.tint, required this.unlit, this.ring, this.dash, this.dots, this.halo, this.gap, this.haloW = 1.5});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2;
    if (halo != null) {
      // the web app's box-shadow rings: 2 px of the card, then the ring
      canvas.drawCircle(c, r + 2 + haloW / 2, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = haloW
        ..color = halo!);
    }
    if (unlit.a > 0) canvas.drawCircle(c, r, Paint()..color = unlit);
    if (p >= 1) {
      canvas.drawCircle(c, r, Paint()..color = tint);
    } else if (p > 0) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, -2 * math.pi * p, true, Paint()..color = tint);
    }
    if (ring != null) {
      canvas.drawCircle(c, r - .75, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = ring!);
    }
    final pat = dash ?? dots;
    if (pat != null) {
      final rr = r - .75, circ = 2 * math.pi * rr, seg = dash != null ? 4.5 : 1.5, gapL = dash != null ? 3.0 : 2.0;
      final n = math.max(4, (circ / (seg + gapL)).round()), step = 2 * math.pi / n, sweep = step * seg / (seg + gapL);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = dots != null ? StrokeCap.round : StrokeCap.butt
        ..color = pat;
      for (var i = 0; i < n; i++) {
        canvas.drawArc(Rect.fromCircle(center: c, radius: rr), -math.pi / 2 + i * step, dots != null ? .001 : sweep, false, paint);
      }
    }
  }

  @override
  bool shouldRepaint(DayDisc o) => o.p != p || o.tint != tint || o.unlit != unlit || o.ring != ring || o.dash != dash || o.dots != dots || o.halo != halo || o.haloW != haloW;
}

/// The moon of this month's row: a small night with the moon filling counter-clockwise, one slice for every day this month with a fast.
class _MonthMoon extends StatefulWidget {
  final double p;
  final int play;
  const _MonthMoon({required this.p, required this.play});
  @override
  State<_MonthMoon> createState() => _MonthMoonState();
}

class _MonthMoonState extends State<_MonthMoon> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100), value: 1);
  @override
  void didUpdateWidget(_MonthMoon old) {
    super.didUpdateWidget(old);
    if (old.play != widget.play && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false) && widget.p > 0) c.forward(from: 0);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: SizedBox.square(
          dimension: 44,
          child: AnimatedBuilder(
            animation: c,
            builder: (context, _) => CustomPaint(painter: _MoonP(widget.p * (1 - math.pow(1 - c.value, 3)))),
          ),
        ),
      );
}

class _MoonP extends CustomPainter {
  final double p;
  _MoonP(this.p);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(size.center(Offset.zero), size.width / 2, Paint()..color = _night);
    canvas.drawCircle(size.center(Offset.zero), size.width / 2 - .25, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .5
      ..color = const Color(0x29FFFFFF));
    canvas.save();
    final inner = size.width * 74 / 84 / 36; // the moon keeps its share of the night at any size
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(inner);
    canvas.drawCircle(Offset.zero, 16, Paint()..color = const Color(0x1FFFFFFF));
    if (p > 0) {
      final rect = Rect.fromCircle(center: Offset.zero, radius: 16);
      final lit = Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.32, -.4),
          radius: .8,
          colors: [Color(0xFFFFFFFF), Color(0xFFEEE8D9), Color(0xFFCFC7B2)],
          stops: [0, .55, 1],
        ).createShader(rect);
      if (p >= 1) {
        canvas.drawCircle(Offset.zero, 16, lit);
      } else {
        canvas.drawArc(rect, -math.pi / 2, -2 * math.pi * p, true, lit);
      }
    }
    final crater = Paint()..color = const Color(0x47786E5A);
    canvas.drawCircle(const Offset(-5.6, -4.8), 2.6, crater);
    canvas.drawCircle(const Offset(4.4, 4.6), 3.4, crater);
    canvas.drawCircle(const Offset(3.6, -7.6), 1.6, crater);
    canvas.drawCircle(Offset.zero, 16, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .5
      ..color = const Color(0x38FFFFFF));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MoonP o) => o.p != p;
}

class _Dash extends CustomPainter {
  final Color c;
  _Dash(this.c);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = c
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, size.height / 2), Offset(math.min(x + 4, size.width), size.height / 2), p);
    }
  }

  @override
  bool shouldRepaint(_Dash o) => o.c != c;
}

/// The moon that carries a bar's count of fasts (and stands for it in the key): a pale disc with a soft rim.
const _moonFill = Color(0xFFFFFBEB), _moonInk = Color(0xFF3D3000);

class _Moon extends CustomPainter {
  final bool dark;
  _Moon(this.dark);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = _moonFill);
    canvas.drawCircle(c, r - .5, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = dark ? const Color(0x00000000) : _barEdge.withValues(alpha: .6));
  }

  @override
  bool shouldRepaint(_Moon o) => o.dark != dark;
}

/// The bars of Average fast, drawn on the web app's 320 × 196 grid: a column per week or month, rounded on top, with its
/// hours above and a small moon at its foot holding how many fasts it was. The chosen column is lit, the others glow softly.
/// One dashed line marks the average of all the fasts shown (the week's or the month's), its hours in the left margin.
class _AvgPainter extends CustomPainter {
  final List<({int n, double h, String lab})> bars;
  final int sel;
  final double avg, grow;
  final Palette pal;
  final bool zh;
  _AvgPainter({required this.bars, required this.sel, required this.avg, required this.grow, required this.pal, required this.zh});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 320, size.height / 196);
    const W = 320.0, hh = 196.0, l = 34.0, r = 6.0, top = 24.0, bot = 26.0, pH = hh - top - bot, pW = W - l - r;
    final n = bars.length;
    var mx = avg;
    for (final b in bars) {
      if (b.n > 0) mx = math.max(mx, b.h);
    }
    final ymax = math.max(20, (mx * 1.12 / 4).ceil() * 4).toDouble();
    double y(double v) => top + pH - pH * v / ymax;
    TextPainter tp(String t, double fs, FontWeight w, Color c) => TextPainter(
          text: TextSpan(text: t, style: TextStyle(fontFamily: kFont, fontSize: fs, fontWeight: w, color: c, fontFeatures: const [FontFeature.tabularFigures()])),
          textDirection: TextDirection.ltr,
        )..layout();
    void text(String t, double x, double yy, {bool on = false, bool clear = false}) {
      final p = tp(t, 11, on ? FontWeight.w700 : FontWeight.w500, on ? pal.label : pal.label2), at = Offset(x - p.width / 2, yy - p.height * .78);
      // a value above a column keeps the average's dashes out of its way
      if (clear) canvas.drawRect((at & p.size).inflate(2), Paint()..color = pal.card);
      p.paint(canvas, at);
    }

    // the ground line
    canvas.drawLine(Offset(l, top + pH), Offset(W - r, top + pH), Paint()
      ..color = pal.separator
      ..strokeWidth = .5);

    final show = Curves.easeOut.transform(((grow - .55) / .45).clamp(0.0, 1.0));
    // the average: a dashed line behind the columns, its hours in a small pill in the margin
    if (avg > 0) {
      final ay = y(avg), gp = Paint()
        ..color = pal.label2.withValues(alpha: .9 * show)
        ..strokeWidth = 1.2;
      for (var x = l; x < W - r; x += 7) {
        canvas.drawLine(Offset(x, ay), Offset(math.min(x + 4, W - r), ay), gp);
      }
      final p = tp(numTxt(avg), 10, FontWeight.w700, pal.label.withValues(alpha: show));
      final pw = p.width + 8, box = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(l - 3 - pw / 2, ay), width: pw, height: 15), const Radius.circular(7.5));
      canvas.drawRRect(box, Paint()..color = pal.fill.withValues(alpha: pal.fill.a * show));
      p.paint(canvas, Offset(box.left + 4, ay - p.height / 2));
    }

    final col = pW / n, bw = math.min(40.0, col - 14);
    for (var i = 0; i < n; i++) {
      final b = bars[i], cx = l + col * (i + .5), x = cx - bw / 2, on = i == sel;
      if (b.n > 0) {
        final h = math.max(3.0, pH * b.h / ymax) * math.max(.02, grow), yy = top + pH - h, rr = math.min(8.0, bw / 2);
        final rect = RRect.fromLTRBAndCorners(x, yy, x + bw, top + pH, topLeft: Radius.circular(rr), topRight: Radius.circular(rr));
        canvas.drawRRect(rect, Paint()..color = on ? pal.tint : pal.tint.withValues(alpha: pal.dark ? .42 : .38));
        if (!pal.dark) {
          canvas.drawRRect(rect.deflate(.5), Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = _barEdge.withValues(alpha: on ? 1 : .45));
        }
        text(numTxt(b.h), cx, yy - 6, on: on, clear: true);
        // the count of fasts, in a small moon at the foot of the column
        final d = math.min(18.0, bw - 8);
        if (show > 0 && h >= d + 8) {
          final c = Offset(cx, top + pH - 4 - d / 2);
          canvas.drawCircle(c, d / 2, Paint()..color = _moonFill.withValues(alpha: show));
          final p = tp('${b.n}', 10.5, FontWeight.w700, _moonInk.withValues(alpha: show));
          p.paint(canvas, c - Offset(p.width / 2, p.height / 2));
        }
      } else {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, top + pH - 3, bw, 3), const Radius.circular(1.5)), Paint()..color = pal.fill2);
      }
      text(b.lab, cx, hh - 8, on: on);
    }
  }

  @override
  bool shouldRepaint(_AvgPainter o) => true;
}

/// Centred text whose lines are balanced (CSS text-wrap: balance): the narrowest width that keeps the same number
/// of lines, so a two-line sentence breaks near its middle instead of leaving one word alone.
class Balanced extends StatelessWidget {
  final String text;
  final TextStyle style;
  const Balanced(this.text, {super.key, required this.style});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final ts = DefaultTextStyle.of(context).style.merge(style), scaler = MediaQuery.textScalerOf(context);
        TextPainter at(double w) => TextPainter(text: TextSpan(text: text, style: ts), textDirection: Directionality.of(context), textScaler: scaler)..layout(maxWidth: w);
        final full = at(box.maxWidth), lines = full.computeLineMetrics().length;
        var lo = 0.0, hi = box.maxWidth;
        if (lines > 1) {
          for (var i = 0; i < 12; i++) {
            final mid = (lo + hi) / 2, p = at(mid);
            if (p.computeLineMetrics().length > lines) {
              lo = mid;
            } else {
              hi = mid;
            }
            p.dispose();
          }
        }
        full.dispose();
        return Center(child: SizedBox(width: lines > 1 ? hi + 1 : null, child: Text(text, textAlign: TextAlign.center, style: style)));
      });
}

/// Under Average fast, for someone with a few fasts (the web app's .imph): "Used another app? Bring your past fasts." and
/// an x that closes it for good. It goes by itself after an import, 14 days, or more than 5 finished fasts.
class _ImpTip extends StatefulWidget {
  final Store s;
  const _ImpTip({super.key, required this.s});
  @override
  State<_ImpTip> createState() => _ImpTipState();
}

class _ImpTipState extends State<_ImpTip> {
  bool out = false;

  void _close() {
    if (out) return;
    Haptics.play('select');
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    setState(() => out = true);
    Future<void>.delayed(Duration(milliseconds: reduce ? 0 : 220), () => widget.s.set(() => widget.s.impTip = 'off'));
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context);
    final base = TextStyle(fontSize: 15, height: 1.35, color: pal.label2);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: out ? 0 : 1,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 200),
        offset: out ? const Offset(0, .08) : Offset.zero,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
          decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(14)),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  child: GestureDetector(
                    key: const ValueKey('impTipGo'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => importSheet(context, widget.s),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text.rich(
                            TextSpan(
                              style: base,
                              children: [
                                TextSpan(text: zh ? '用过别的应用？' : 'Used another app? '),
                                TextSpan(
                                  text: zh ? '导入以前的断食记录。' : 'Bring your past fasts.',
                                  style: TextStyle(fontWeight: FontWeight.w600, color: pal.label),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: zh ? '关闭' : 'Close',
                child: GestureDetector(
                  key: const ValueKey('impTipX'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _close,
                  child: SizedBox.square(
                    dimension: 44,
                    child: Center(child: LineIcon('M7 7l10 10M17 7 7 17', size: 16, stroke: 2.2, color: pal.label2)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
