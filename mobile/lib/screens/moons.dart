// Moons (0.187.0, Ramadan mode step 3 of 7): in Ramadan mode the Days tab shows the season as a month of moons, the web
// app's design B (moonsHtml, ramDaySheet, ramMakeupSheet; TEEBO picked "Moons = weekday calendar with rings",
// 2026-11-18). Each day is that evening's real moon with a ring for its mark: a gold ring kept, a dashed ring not
// fasting, a gold ring with a dot made up. A day marks itself at sunset (state/ram.dart); tap one to change it. ✦ marks the
// odd nights of the last ten. The days to make up are a private list: only the person sees any of it, and nothing asks
// for a reason.
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../core/core.dart';
import '../core/ramadan.dart';
import '../native/haptics.dart';
import '../state/ram.dart';
import '../state/store.dart';
import '../ui/fmt.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import 'me_sheets.dart' show PickRow;
import 'today.dart' show TodayScreen;

/// The colours of Moons: the ring (lamp amber at night, a deeper amber by day so it reads on white), the unlit moon.
Color moRing(Palette p) => p.dark ? const Color(0xFFF5C26B) : const Color(0xFFB97A10);
Color moInk(Palette p) => p.dark ? const Color(0xFFF5C26B) : const Color(0xFF855600);
Color moDark(Palette p) => p.dark ? const Color(0xFF2A3158) : const Color(0xFF232A52);

const _moShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _wdLong = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _wdZh = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
const _moLong = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

/// "Feb 8" / "2月8日".
String moShort(String k, bool zh) {
  final d = keyToDate(k);
  return zh ? '${d.month}月${d.day}日' : '${_moShort[d.month - 1]} ${d.day}';
}

/// "Saturday, February 20" / "2月20日周六"; with [year], "…, 2027" / "2027年…".
String moLong(String k, bool zh, {bool year = false}) {
  final d = keyToDate(k);
  return zh ? '${year ? '${d.year}年' : ''}${d.month}月${d.day}日${_wdZh[d.weekday - 1]}' : '${_wdLong[d.weekday - 1]}, ${_moLong[d.month - 1]} ${d.day}${year ? ', ${d.year}' : ''}';
}

/// The moon on the evening of date [k] (19:00), as its phase angle (0 new, pi full).
double moEvening(String k) => moonPhase(keyToMs(k) + 19 * H);

/// A flat moon: a dark disc with its lit part, as seen from the north.
class MoonIcon extends StatelessWidget {
  final double phase, size, dim;
  const MoonIcon({super.key, required this.phase, this.size = 28, this.dim = 1});
  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Opacity(
      opacity: dim,
      child: CustomPaint(size: Size.square(size), painter: _MoonP(phase, moDark(p), p.moon, p.separator)),
    );
  }
}

class _MoonP extends CustomPainter {
  final double ph;
  final Color dark, lit, edge;
  _MoonP(this.ph, this.dark, this.lit, this.edge);
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 * 10 / 12, c = size.center(Offset.zero);
    canvas.drawCircle(c, r, Paint()..color = dark);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = .6 * size.width / 24,
    );
    final f = (1 - math.cos(ph)) / 2; // the lit share
    if (f < .02) return;
    if (f > .98) {
      canvas.drawCircle(c, r, Paint()..color = lit);
      return;
    }
    final wane = ph > math.pi, side = wane ? -1.0 : 1.0, tx = r * (1 - 2 * f) * side;
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..arcToPoint(Offset(c.dx, c.dy + r), radius: Radius.circular(r), clockwise: side > 0)
      ..arcToPoint(Offset(c.dx, c.dy - r), radius: Radius.elliptical(tx.abs().clamp(.01, r), r), clockwise: (tx > 0) != (side > 0) ? side > 0 : side < 0)
      ..close();
    canvas.drawPath(path, Paint()..color = lit);
  }

  @override
  bool shouldRepaint(_MoonP o) => o.ph != ph || o.dark != dark || o.lit != lit;
}

/// A mark's ring: 'kept' gold, 'made' gold with a dot, 'rest' dashed grey, 'open' dashed (the possible day 30), '' none.
class MarkRing extends StatelessWidget {
  final String mark;
  final double size;
  final Widget? child;
  const MarkRing({super.key, required this.mark, this.size = 38, this.child});
  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return CustomPaint(
      size: Size.square(size),
      painter: _RingP(mark, moRing(p), p.label2, p.card, size),
      child: SizedBox.square(
        dimension: size,
        child: Center(child: child),
      ),
    );
  }
}

class _RingP extends CustomPainter {
  final String m;
  final Color ring, grey, card;
  final double sz;
  _RingP(this.m, this.ring, this.grey, this.card, this.sz);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), k = sz / 38;
    if (m == 'kept' || m == 'made') {
      canvas.drawCircle(
        c,
        size.width / 2 - k,
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * k,
      );
      if (m == 'made') {
        final d = Offset(size.width - 2 * k, 2 * k);
        canvas.drawCircle(d, 6 * k, Paint()..color = card);
        canvas.drawCircle(d, 4 * k, Paint()..color = ring);
      }
    } else if (m == 'rest' || m == 'open') {
      final pnt = Paint()
        ..color = grey
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * k;
      const n = 16;
      final r = size.width / 2 - .8 * k;
      for (var i = 0; i < n; i++) {
        canvas.drawArc(Rect.fromCircle(center: c, radius: r), i * 2 * math.pi / n, math.pi / n, false, pnt);
      }
    }
  }

  @override
  bool shouldRepaint(_RingP o) => o.m != m || o.ring != ring || o.grey != grey || o.card != card;
}

/// Moons, in place of Days while Ramadan mode is on.
class MoonsView extends StatelessWidget {
  final Store s;
  final int now;
  const MoonsView({super.key, required this.s, required this.now});

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context);
    String l(String en, String z) => zh ? z : en;
    final ss = s.ramSeasonNow(now);
    if (ss == null) return const SizedBox.shrink();
    final t = dayKey(now), end = addDays(ss.start, ss.days - 1), y = s.ramYear(ss.cal);
    final count = {'kept': 0, 'rest': 0, 'made': 0};
    for (var n = 1; n <= ss.days; n++) {
      final m = s.ramMark(addDays(ss.start, n - 1));
      if (m.isNotEmpty) count[m] = count[m]! + 1;
    }
    final owed = s.ramOwed.length;
    final eidOpen = ss.days == 29 && !s.ramAdj.eid.containsKey(ss.cal);
    Widget tile(String m, String label) => Expanded(
      child: Container(
        key: ValueKey('moTile-$m'),
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 11),
        decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
        child: Column(
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                MarkRing(mark: m, size: 14),
                const SizedBox(width: 6),
                Text(
                  '${count[m]}',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, height: 1.1, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, height: 1.2, color: pal.label2),
            ),
          ],
        ),
      ),
    );
    final wd = zh ? const ['一', '二', '三', '四', '五', '六', '日'] : const ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final lead = keyToDate(ss.start).weekday - 1;
    final cells = <Widget>[
      for (var i = 0; i < lead; i++) const SizedBox.shrink(),
      for (var n = 1; n <= ss.days; n++) _cell(context, addDays(ss.start, n - 1), n, t, zh),
      if (eidOpen)
        Semantics(
          button: true,
          label: l('Day 30, only if the new moon isn’t seen', '第 30 天，只在没见到新月时才有'),
          excludeSemantics: true,
          child: Pressable(
            key: const ValueKey('moDay30'),
            onTap: () => ramEidSheet(context, s, ss.cal),
            child: _cellBody(
              pal,
              MarkRing(
                mark: 'open',
                child: Text(
                  '?',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: pal.label2),
                ),
              ),
              '30',
              false,
              false,
            ),
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l('Moons', '月相'),
                key: const ValueKey('moTitle'),
                style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, height: 1.15, letterSpacing: -.6, color: pal.label),
              ),
              const SizedBox(height: 2),
              Text(
                '${l('Ramadan', '斋月')}${y != null ? ' $y' : ''} · ${moShort(ss.start, zh)}${l(' to ', ' 至 ')}${moShort(end, zh)}',
                key: const ValueKey('moSub'),
                style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Row(children: [tile('kept', l('Kept', '已完成')), const SizedBox(width: 8), tile('rest', l('Not fasting', '不斋戒')), const SizedBox(width: 8), tile('made', l('Made up', '已补'))]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            key: const ValueKey('moCal'),
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
            decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
            child: Column(
              children: [
                Row(
                  children: [
                    for (final w in wd)
                      Expanded(
                        child: ExcludeSemantics(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 4, bottom: 6),
                            child: Text(
                              w,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: pal.label2),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                for (var r = 0; r * 7 < cells.length; r++)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(children: [for (var c = 0; c < 7; c++) Expanded(child: r * 7 + c < cells.length ? cells[r * 7 + c] : const SizedBox.shrink())]),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 8, 32, 16),
          child: Text(
            l('Each day marks itself at sunset. Tap a day to change it.\n✦ Odd nights of the last ten.', '每天日落时自动标记，点一天可以更改。\n✦ 最后十夜里的单数夜。'),
            style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2),
          ),
        ),
        Group(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          children: [
            ValueRow(
              l('Days to make up', '待补天数'),
              key: const ValueKey('moOwed'),
              value: '$owed',
              trailing: Padding(
                padding: const EdgeInsets.only(left: 10),
                child: LineIcon(LineIcon.chev, size: 8, box: 8, stroke: 2, color: pal.label3),
              ),
              onTap: () => ramMakeupSheet(context, s),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 16),
          child: Text(l('Only you can see this.', '只有你自己看得到。'), style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2)),
        ),
      ],
    );
  }

  Widget _cell(BuildContext context, String k, int n, String t, bool zh) {
    final pal = Palette.of(context), m = s.ramMark(k), odd = n >= 21 && n.isOdd, fut = keyLT(t, k), today = k == t;
    String l(String en, String z) => zh ? z : en;
    final mt = {'kept': l('Kept', '已完成'), 'rest': l('Not fasting', '不斋戒'), 'made': l('Made up', '已补')}[m];
    return Semantics(
      button: true,
      selected: today,
      label: '${l('Day $n', '第 $n 天')}, ${moLong(k, zh)}${mt != null ? ', $mt' : ''}${odd ? l(', odd night', '，单数夜') : ''}',
      excludeSemantics: true,
      child: Pressable(
        key: ValueKey('moDay-$k'),
        scale: .94,
        onTap: () {
          Haptics.play('light');
          ramDaySheet(context, s, k);
        },
        child: _cellBody(
          pal,
          MarkRing(
            mark: m,
            child: MoonIcon(phase: moEvening(k), dim: fut ? .4 : (m == 'rest' ? .45 : (m.isEmpty ? .75 : 1))),
          ),
          '$n',
          today,
          odd,
        ),
      ),
    );
  }

  Widget _cellBody(Palette pal, Widget ring, String n, bool today, bool odd) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 60),
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ring,
              const SizedBox(height: 2),
              Container(
                height: 18,
                constraints: const BoxConstraints(minWidth: 22),
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: today ? BoxDecoration(color: pal.tint, borderRadius: BorderRadius.circular(9)) : null,
                child: Text(
                  n,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1,
                    fontWeight: today ? FontWeight.w700 : FontWeight.w500,
                    color: today ? pal.onTint : pal.label2,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (odd)
          Positioned(
            top: 1,
            child: Transform.translate(
              offset: const Offset(22, 0),
              child: Text('✦', style: TextStyle(fontSize: 10, height: 1, color: moRing(pal))),
            ),
          ),
      ],
    ),
  );
}

/// A day of Ramadan: its moon, dawn and iftar, and Kept / Not fasting / Made up (once its sunset has passed).
void ramDaySheet(BuildContext context, Store s, String k) {
  showSheet(
    context,
    (c) => ListenableBuilder(
      listenable: s,
      builder: (c, _) {
        final zh = Lang.of(c), now = TodayScreen.clock();
        String l(String en, String z) => zh ? z : en;
        final ss = s.ramSeasonOf(k), n = ss?.n ?? 0, m = s.ramMark(k), tt = s.ramTimesOf(k), ok = s.ramSettable(k, now);
        Widget pick(String v, String label, String sub) => PickRow(
          key: ValueKey('moSet-$v'),
          title: label,
          sub: sub,
          sel: m == v,
          onTap: () {
            Haptics.play('select');
            s.ramSet(k, v, now);
          },
        );
        final made = s.ramMade[k];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 10),
              child: Center(child: MoonIcon(phase: moEvening(k), size: 64)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                '${n > 0 ? '${l('Day $n', '第 $n 天')} · ' : ''}${moLong(k, zh)}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.25, color: Palette.of(c).label),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Text(
                '${l('Fajr', '晨礼')} ${clockMs(tt.dawn)} · ${l('Iftar', '开斋')} ${clockMs(tt.iftar)}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, height: 1.4, color: Palette.of(c).label2),
              ),
            ),
            if (ok)
              Group(
                children: [
                  pick('kept', l('Kept', '已完成'), ''),
                  pick('rest', l('Not fasting', '不斋戒'), l('Joins your days to make up', '记入待补天数')),
                  pick('made', l('Made up', '已补'), m == 'made' && made != null ? l('On ${moShort(made, zh)}', '补于 ${moShort(made, zh)}') : l('Fasted on another day', '在另一天补上了')),
                ],
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Text(
                  k == dayKey(now) ? l('Today marks itself at sunset.', '今天会在日落时自动标记。') : l('This day hasn’t come yet.', '这一天还没到。'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, height: 1.4, color: Palette.of(c).label2),
                ),
              ),
            Btn(l('Done', '完成'), sec: true, onTap: () => Navigator.of(c).pop()),
          ],
        );
      },
    ),
  );
}

/// The days to make up: private, oldest first, each with Made up.
void ramMakeupSheet(BuildContext context, Store s) {
  Haptics.play('light');
  showSheet(
    context,
    (c) => ListenableBuilder(
      listenable: s,
      builder: (c, _) {
        final zh = Lang.of(c), pal = Palette.of(c), ow = s.ramOwed;
        String l(String en, String z) => zh ? z : en;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHead(l('Days to make up', '待补天数'), lede: l('Only you can see this. Tap Made up once you have fasted it.', '只有你自己看得到。补完一天就点“已补”。')),
            if (ow.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Text(
                  l('Nothing to make up.', '没有待补的天数。'),
                  key: const ValueKey('moNone'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: pal.label2),
                ),
              )
            else
              Group(
                children: [
                  for (final k in ow)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.ramSeasonOf(k) != null ? l('Day ${s.ramSeasonOf(k)!.n}', '第 ${s.ramSeasonOf(k)!.n} 天') : moShort(k, zh), style: TextStyle(fontSize: 17, color: pal.label)),
                                Text(moLong(k, zh, year: true), style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2)),
                              ],
                            ),
                          ),
                          Pressable(
                            key: ValueKey('moMade-$k'),
                            onTap: () {
                              Haptics.play('select');
                              s.ramMadeUp(k, TodayScreen.clock());
                            },
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              alignment: Alignment.center,
                              child: Text(
                                l('Made up', '已补'),
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: moInk(pal)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            Btn(l('Done', '完成'), sec: true, onTap: () => Navigator.of(c).pop()),
          ],
        );
      },
    ),
  );
}

/// The evening of day 29 (Today's button, and Moons' day 30): has Eid been announced where the person lives?
void ramEidSheet(BuildContext context, Store s, String cal) {
  Haptics.play('light');
  showSheet(context, (c) {
    String l(String en, String z) => Lang.of(c) ? z : en;
    void pick(bool eid) {
      Navigator.of(c).pop();
      s.ramEid(cal, eid);
      Haptics.play('select');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('Is Eid tomorrow?', '明天是开斋节吗？'), lede: l('Go by the announcement where you live. If the new moon was not seen, Ramadan has a 30th day.', '以你所在地的宣布为准。如果没有看到新月，斋月还有第 30 天。')),
        Btn(l('Yes, Eid tomorrow', '是的，明天是开斋节'), key: const ValueKey('eidYes'), onTap: () => pick(true)),
        Btn(l('Not yet, one more day', '还没有，再斋戒一天'), key: const ValueKey('eidNo'), sec: true, onTap: () => pick(false)),
      ],
    );
  });
}
