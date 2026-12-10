// Prayer times (0.188.0, step 4 of 7): the web app's prayerSheet, prMethodSheet, prRemSheet and prTableSheet (0.120.0 to
// 0.121.0), on the phone's prayer engine. A companion to a prayer app: no call to prayer, no Quran or duas (Tengbo,
// 2026-12-09). Opened from Today's arc in Ramadan mode and from Me. The Qibla row opens qibla_sheet.dart (0.189.0).
//
// New here: "Match your mosque" moves a time by a few minutes to match a mosque's printed timetable. Fajr only earlier and
// Maghrib only later (RamPraySet, prayAdjRange), so the fast never begins later or ends sooner than the method says.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../core/core.dart';
import '../core/prayer.dart';
import '../core/qibla.dart';
import '../core/ramadan.dart';
import '../native/haptics.dart';
import '../native/notify.dart';
import '../native/push.dart';
import '../state/ram.dart';
import '../state/store.dart';
import '../ui/fmt.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import 'health_sheet.dart' show SwitchRow;
import 'me_sheets.dart' show PickRow;
import 'moons.dart' show moRing, moInk;
import 'qibla_sheet.dart' show qbDir, qiblaSheet;
import 'today.dart' show TodayScreen;

String prayName(String k, bool zh) => zh ? prayNames[k]!.$2 : prayNames[k]!.$1;

/// The six moments of a day in order, with their keys.
List<(String, int)> praySix(PrayerDay p) => [('fajr', p.fajr), ('sunrise', p.sunrise), ('dhuhr', p.dhuhr), ('asr', p.asr), ('maghrib', p.maghrib), ('isha', p.isha)];

/// The short name of a method, for a row's value.
String prayMethodShort(String id, bool zh) {
  final m = prayerMethod(id);
  final i = (zh ? m.zh : m.en).indexOf(zh ? '（' : ' (');
  return i > 0 ? (zh ? m.zh : m.en).substring(0, i) : (zh ? m.zh : m.en);
}

String prayRemTxt(Store s, bool zh) {
  final r = [
    for (final k in pray5)
      if (s.prayRem.contains(k)) prayName(k, zh),
  ];
  final n = r.length + (s.suhoorRem ? 1 : 0);
  if (n == 0) return zh ? '关闭' : 'Off';
  if (r.length == 5 && s.suhoorRem) return zh ? '全部' : 'All';
  return zh ? '$n 个' : '$n on';
}

Widget _gh(BuildContext c, String t) => Padding(
  padding: const EdgeInsets.fromLTRB(32, 0, 32, 6),
  child: Text(
    t,
    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, letterSpacing: .07, color: Palette.of(c).label2),
  ),
);

Widget _chev(Palette p) => Padding(
  padding: const EdgeInsets.only(left: 10),
  child: LineIcon(LineIcon.chev, size: 8, box: 8, stroke: 2, color: p.label3),
);

/// The sheet: the next prayer and its countdown, the day's sun path, the six times, then the settings.
void prayerSheet(BuildContext context, Store s) {
  Haptics.play('light');
  showSheet(context, (c) => _PrayerSheet(s: s));
}

class _PrayerSheet extends StatefulWidget {
  final Store s;
  const _PrayerSheet({required this.s});
  @override
  State<_PrayerSheet> createState() => _PrayerSheetState();
}

class _PrayerSheetState extends State<_PrayerSheet> {
  Timer? _t;
  Store get s => widget.s;

  @override
  void initState() {
    super.initState();
    // the countdown ticks each second; when it reaches the prayer the sheet moves on to the next one by itself
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: s, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), now = TodayScreen.clock();
    String l(String en, String z) => zh ? z : en;
    final nx = s.prayNext(now), tmr = dayKey(nx.at) != dayKey(now) && nx.k == 'fajr';
    final day = s.prayDayAt(tmr ? nx.at : now), pi = placeInfo(s.place, now);
    final m = prayerMethod(s.prayM), hanafi = s.prayAsr == null ? m.hanafi : s.prayAsr == 2;
    final adj = pray5.any((k) => s.prayAdjOf(k) != 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('Prayer times', '礼拜时间')),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Container(
            key: const ValueKey('prCard'),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(tmr ? l('Next prayer, tomorrow', '下一次礼拜，明天') : l('Next prayer', '下一次礼拜'), style: TextStyle(fontSize: 13, color: pal.label2)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(999)),
                      child: Text(
                        placeName(s.place, zh),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: pal.label2),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        prayName(nx.k, zh),
                        key: const ValueKey('prNext'),
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1.15, letterSpacing: -.4, color: pal.label),
                      ),
                    ),
                    Semantics(
                      label: l('Time until ${prayName(nx.k, zh)}', '距离${prayName(nx.k, zh)}'),
                      child: Text(
                        hms(((nx.at - now) / 1000).ceil()),
                        key: const ValueKey('prCd'),
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ExcludeSemantics(
                  child: LayoutBuilder(
                    builder: (context, b) => CustomPaint(size: Size(b.maxWidth, b.maxWidth * 118 / 326), painter: _SunPathP(pal, day, tmr ? -1 : placeHour(pi, now), now, nx.at)),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (final (k, ms) in praySix(day))
                      Expanded(
                        child: Column(
                          key: ValueKey('prT-$k'),
                          children: [
                            Text(
                              prayName(k, zh),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, height: 1.3, color: k == nx.k ? moInk(pal) : pal.label2, fontWeight: k == nx.k ? FontWeight.w600 : FontWeight.w400),
                            ),
                            Text(
                              clockMs(ms),
                              style: TextStyle(fontSize: 15, height: 1.3, fontWeight: FontWeight.w600, color: k == nx.k ? moInk(pal) : pal.label, fontFeatures: const [FontFeature.tabularFigures()]),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 16),
          child: Text(
            '${dateLbl(day.dhuhr, zh)} · ${zh ? m.zh : m.en} · ${hanafi ? l('Asr Hanafi', '晡礼：哈乃斐') : l('Asr standard', '晡礼：标准')}${adj ? l(' · Matched to your mosque', ' · 已按清真寺调整') : ''}${l('. Worked out on this phone.', '。在这台手机上计算。')}',
            key: const ValueKey('prFoot'),
            style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2),
          ),
        ),
        Group(
          children: [
            ValueRow(l('Qibla', '礼拜朝向'), key: const ValueKey('prQibla'), value: qbDir(qibla(pi.lat, pi.lon).deg, zh), trailing: _chev(pal), onTap: () => qiblaSheet(context, s)),
            ValueRow(l('Calculation method', '计算方法'), key: const ValueKey('prMethod'), value: prayMethodShort(s.prayM, zh), trailing: _chev(pal), onTap: () => prayMethodSheet(context, s)),
            ValueRow(l('Match your mosque', '按清真寺调整'), key: const ValueKey('prAdj'), value: adj ? l('Adjusted', '已调整') : l('Off', '关闭'), trailing: _chev(pal), onTap: () => prayAdjSheet(context, s)),
            ValueRow(l('Reminders', '提醒'), key: const ValueKey('prRem'), value: prayRemTxt(s, zh), trailing: _chev(pal), onTap: () => prayRemSheet(context, s)),
            ValueRow(l('This month', '本月'), key: const ValueKey('prMonth'), trailing: _chev(pal), onTap: () => prayMonthSheet(context, s)),
          ],
        ),
        Btn(l('Done', '完成'), sec: true, onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// The sun path's horizon line, in the graph's 326 by 118 space.
const sunPathHz = 72.0;

/// Where the sun path is at the place's hour [h] (0 to 24), in the graph's 326 by 118 space: the day rises up to 56
/// above the line and the night always sinks 32 below it at most, whatever the season. In an Oslo winter (6 hours of
/// day) the old scale sent the night far below the card (Tengbo's phone, 10 December 2026).
double sunPathY(PrayerDay d, double h) {
  const amp = 56.0, deep = 32.0;
  final base = d.fajr - (d.hour(d.fajr) * H).round();
  final noon = (d.dhuhr - base) / H - 2 / 60, c0 = math.cos(2 * math.pi * ((d.sunrise - base) / H - noon) / 24);
  final q = (math.cos(2 * math.pi * (h - noon) / 24) - c0) / (1 - c0), low = (-1 - c0) / (1 - c0);
  return q > 0 ? sunPathHz - amp * q : sunPathHz + deep * (q / low).clamp(0.0, 1.0);
}

/// The day's sun path, 0:00 to 24:00: above the line is day. Filled dots have passed, the gold one is next, the sun or
/// moon is now, hollow dots are ahead. [hp] is the place's hour now (-1 for tomorrow's times).
class _SunPathP extends CustomPainter {
  final Palette pal;
  final PrayerDay d;
  final double hp;
  final int now, next;
  _SunPathP(this.pal, this.d, this.hp, this.now, this.next);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 326);
    const w = 326.0, hz = sunPathHz;
    final base = d.fajr - (d.hour(d.fajr) * H).round();
    double hr(int ms) => (ms - base) / H;
    double x(double h) => 8 + (w - 16) * h.clamp(0, 24) / 24;
    double y(double h) => sunPathY(d, h);

    final path = Path();
    for (var i = 0; i <= 96; i++) {
      final h = i / 4;
      i == 0 ? path.moveTo(x(h), y(h)) : path.lineTo(x(h), y(h));
    }
    // the day: the part of the curve above the horizon, filled softly
    canvas.save();
    canvas.clipRect(const Rect.fromLTWH(0, 0, w, hz));
    final fill = Path.from(path)
      ..lineTo(x(24), hz)
      ..lineTo(x(0), hz)
      ..close();
    canvas.drawPath(fill, Paint()..color = moRing(pal).withValues(alpha: pal.dark ? .16 : .12));
    canvas.restore();
    canvas.drawLine(
      const Offset(0, hz),
      const Offset(w, hz),
      Paint()
        ..color = pal.separator
        ..strokeWidth = 1,
    );
    Paint line(Color c, double sw) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, line(pal.fill2, 2.5));
    if (hp >= 0) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, x(hp), 118));
      canvas.drawPath(path, line(pal.label2, 2.5));
      canvas.restore();
    }
    for (final (_, ms) in praySix(d)) {
      final p = Offset(x(hr(ms)), y(hr(ms))), past = hp >= 0 && ms <= now, nx = ms == next;
      if (nx) {
        canvas.drawCircle(p, 6, Paint()..color = moRing(pal));
      } else if (past) {
        canvas.drawCircle(p, 4.5, Paint()..color = pal.label2);
      } else {
        canvas.drawCircle(p, 4.5, Paint()..color = pal.card);
        canvas.drawCircle(p, 4.5, line(pal.label2, 1.5));
      }
    }
    if (hp >= 0) {
      final p = Offset(x(hp), y(hp)), day = now >= d.sunrise && now < d.maghrib;
      final col = day ? const Color(0xFFF5B83D) : (pal.dark ? const Color(0xFFE8E4D8) : const Color(0xFF8E8EA0));
      canvas.drawCircle(p, day ? 13 : 11, Paint()..color = col.withValues(alpha: .25));
      canvas.drawCircle(p, 8, Paint()..color = col);
    }
  }

  @override
  bool shouldRepaint(_SunPathP o) => o.pal.dark != pal.dark || o.d.fajr != d.fajr || o.hp != hp || o.next != next || (o.now ~/ 60000) != (now ~/ 60000);
}

/// Calculation method and Asr.
void prayMethodSheet(BuildContext context, Store s) {
  showSheet(
    context,
    (c) => ListenableBuilder(
      listenable: s,
      builder: (c, _) {
        final zh = Lang.of(c), now = TodayScreen.clock(), pal = Palette.of(c);
        String l(String en, String z) => zh ? z : en;
        final own = defaultPrayerMethod(placeCountry(s.place)), m = prayerMethod(s.prayM);
        final hanafi = s.prayAsr == null ? m.hanafi : s.prayAsr == 2;
        void pick(String id) {
          Haptics.play('select');
          s.praySet(() {
            s.prayPick = id == own ? null : id;
            // the Asr choice follows the new method unless the person picked one that differs from it
            if (s.prayAsr != null && (s.prayAsr == 2) == prayerMethod(id).hanafi) s.prayAsr = null;
          }, now);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHead(
              l('Calculation method', '计算方法'),
              lede: l(
                'Countries work out Fajr and Isha a little differently. Pick the one your mosque uses. When your fast begins on Today follows it too.',
                '各地计算晨礼和宵礼的方法略有不同。选择你的清真寺所用的方法。“今天”页上斋戒开始的时间也会跟着改变。',
              ),
            ),
            Group(
              children: [
                for (final x in [prayerMethod(own), ...prayerMethods.where((x) => x.id != own)])
                  PickRow(key: ValueKey('prm-${x.id}'), title: zh ? x.zh : x.en, sub: x.id == own ? l('Official where you are', '你所在地的官方方法') : '', sel: x.id == s.prayM, onTap: () => pick(x.id)),
              ],
            ),
            _gh(c, l('Asr', '晡礼')),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Seg(
                key: const ValueKey('prAsr'),
                labels: [l('Standard', '标准'), l('Hanafi', '哈乃斐')],
                selected: hanafi ? 1 : 0,
                onTap: (i) {
                  Haptics.play('select');
                  s.praySet(() => s.prayAsr = (i == 1) == m.hanafi ? null : (i == 1 ? 2 : 1), now);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 0, 32, 16),
              child: Text(
                l('Standard is used by the Shafi‘i, Maliki and Hanbali schools. Hanafi Asr is later.', '标准算法为沙斐仪、马立克、罕百里学派所用；哈乃斐学派的晡礼更晚。'),
                style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2),
              ),
            ),
            Btn(l('Done', '完成'), sec: true, onTap: () => Navigator.of(c).pop()),
          ],
        );
      },
    ),
  );
}

/// Match your mosque: a few minutes earlier or later for each prayer.
void prayAdjSheet(BuildContext context, Store s) {
  showSheet(
    context,
    (c) => ListenableBuilder(
      listenable: s,
      builder: (c, _) {
        final zh = Lang.of(c), now = TodayScreen.clock(), pal = Palette.of(c), d = s.prayDayAt(now);
        String l(String en, String z) => zh ? z : en;
        final times = {'fajr': d.fajr, 'dhuhr': d.dhuhr, 'asr': d.asr, 'maghrib': d.maghrib, 'isha': d.isha};
        Widget step(String k, int dir) {
          final v = s.prayAdjOf(k), r = prayAdjRange(k), can = dir < 0 ? v > r.$1 : v < r.$2;
          return Semantics(
            button: true,
            enabled: can,
            label: dir < 0 ? l('${prayName(k, zh)} a minute earlier', '${prayName(k, zh)}提前一分钟') : l('${prayName(k, zh)} a minute later', '${prayName(k, zh)}推迟一分钟'),
            excludeSemantics: true,
            child: Pressable(
              key: ValueKey('adj-$k-${dir < 0 ? 'minus' : 'plus'}'),
              scale: .9,
              onTap: can
                  ? () {
                      Haptics.play('select');
                      s.prayAdjSet(k, v + dir, now);
                    }
                  : () {},
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Text(
                      dir < 0 ? '−' : '+',
                      style: TextStyle(fontSize: 20, height: 1, fontWeight: FontWeight.w500, color: can ? pal.label : pal.label3),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        String mins(int v) => v == 0 ? l('As calculated', '按计算') : (zh ? '${v > 0 ? '+' : '−'}${v.abs()} 分钟' : '${v > 0 ? '+' : '−'}${v.abs()} min');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHead(l('Match your mosque', '按清真寺调整'), lede: l('If your mosque’s timetable is a few minutes off, move each time to match it.', '如果你的清真寺时间表差几分钟，可以把每个时间调到一致。')),
            Group(
              children: [
                for (final k in pray5)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${prayName(k, zh)}  ${clockMs(times[k]!)}',
                                style: TextStyle(fontSize: 17, height: 1.3, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]),
                              ),
                              Text(
                                mins(s.prayAdjOf(k)),
                                key: ValueKey('adj-$k'),
                                style: TextStyle(fontSize: 13, height: 1.3, color: s.prayAdjOf(k) == 0 ? pal.label2 : moInk(pal)),
                              ),
                            ],
                          ),
                        ),
                        step(k, -1),
                        step(k, 1),
                      ],
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 0, 32, 16),
              child: Text(
                l(
                  'Fajr can only move earlier and Maghrib only later, so your fast never begins later or ends sooner than the method says. Up to 15 minutes.',
                  '晨礼只能提前，昏礼只能推迟，这样斋戒不会比计算方法更晚开始或更早结束。最多 15 分钟。',
                ),
                style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2),
              ),
            ),
            if (s.prayAdj.isNotEmpty) Btn(l('Back to calculated times', '恢复计算时间'), key: const ValueKey('adjReset'), quiet: true, onTap: () => s.praySet(() => s.prayAdj = {}, now)),
            Btn(l('Done', '完成'), sec: true, onTap: () => Navigator.of(c).pop()),
          ],
        );
      },
    ),
  );
}

/// Reminders: half an hour before dawn, and any of the five prayers. Quiet notifications, no call to prayer.
void prayRemSheet(BuildContext context, Store s) {
  showSheet(
    context,
    (c) => ListenableBuilder(
      listenable: Listenable.merge([s, Notify.i]),
      builder: (c, _) {
        final zh = Lang.of(c), now = TodayScreen.clock(), d = s.prayDayAt(now);
        String l(String en, String z) => zh ? z : en;
        final denied = Push.i.perm == 'denied';
        final times = {'fajr': d.fajr, 'dhuhr': d.dhuhr, 'asr': d.asr, 'maghrib': d.maghrib, 'isha': d.isha};
        void on(bool v) {
          if (v) Notify.i.askNow();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHead(l('Reminders', '提醒'), lede: l('A quiet notification at each time you choose. No call to prayer.', '在你选择的时间收到一条安静的通知，没有宣礼声。')),
            if (denied) Note(l('Notifications are off for Bluemoon in the phone\'s Settings.', '轻伴的通知已在手机设置中关闭。')),
            Group(
              children: [
                SwitchRow(
                  key: const ValueKey('remSuhoor'),
                  title: l('Before dawn', '黎明前'),
                  sub: l('Half an hour before suhoor ends (${clockMs(d.fajr - 30 * 60000)})', '封斋结束前半小时（${clockMs(d.fajr - 30 * 60000)}）'),
                  on: !denied && s.suhoorRem,
                  onChanged: denied
                      ? null
                      : (v) {
                          s.praySet(() => s.suhoorRem = v, now);
                          on(v);
                        },
                ),
              ],
            ),
            _gh(c, l('Prayers', '礼拜')),
            Group(
              children: [
                for (final k in pray5)
                  SwitchRow(
                    key: ValueKey('rem-$k'),
                    title: prayName(k, zh),
                    sub: l('Today at ${clockMs(times[k]!)}', '今天 ${clockMs(times[k]!)}'),
                    on: !denied && s.prayRem.contains(k),
                    onChanged: denied
                        ? null
                        : (v) {
                            s.prayRemSet(k, v, now);
                            on(v);
                          },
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

/// This month (the web app's design C, Tengbo 2026-11-20: a table of numbers is too messy): only what changes over the
/// month, when suhoor ends and when iftar comes, first day to last. Then any one day, by arrows or a swipe.
void prayMonthSheet(BuildContext context, Store s) {
  final now = TodayScreen.clock(), ss = s.ramSeasonNow(now);
  if (ss == null) return;
  showSheet(context, (c) => _MonthSheet(s: s, ss: ss, now: now));
}

class _MonthSheet extends StatefulWidget {
  final Store s;
  final RamSeason ss;
  final int now;
  const _MonthSheet({required this.s, required this.ss, required this.now});
  @override
  State<_MonthSheet> createState() => _MonthSheetState();
}

class _MonthSheetState extends State<_MonthSheet> {
  late final PageController _pc;
  late int _i;

  RamSeason get ss => widget.ss;

  @override
  void initState() {
    super.initState();
    final t = dayKey(widget.now);
    final n = ((keyToMs(t) - keyToMs(ss.start)) / D).round();
    _i = n.clamp(0, ss.days - 1);
    _pc = PageController(initialPage: _i);
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _go(int dir) {
    final to = _i + dir;
    if (to < 0 || to >= ss.days) return;
    Haptics.play('select');
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    still ? _pc.jumpToPage(to) : _pc.animateToPage(to, duration: const Duration(milliseconds: 420), curve: const Cubic(.22, 1, .36, 1));
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), s = widget.s;
    String l(String en, String z) => zh ? z : en;
    final last = addDays(ss.start, ss.days - 1);
    final a = s.prayDayAt(keyToMs(ss.start) + 12 * H), z = s.prayDayAt(keyToMs(last) + 12 * H);
    Widget line(String key, String lbl, int x, int y) {
      int mn(int ms) {
        final d = DateTime.fromMillisecondsSinceEpoch(ms);
        return d.hour * 60 + d.minute;
      }

      final d = mn(y) - mn(x);
      final by = l(' by day ${ss.days}', '（到第 ${ss.days} 天）');
      final sub = d == 0 ? l('The same all month', '整个月不变') : (d < 0 ? l('${-d} min earlier$by', '提前 ${-d} 分钟$by') : l('$d min later$by', '推迟 $d 分钟$by'));
      return Padding(
        key: ValueKey(key),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(lbl, style: TextStyle(fontSize: 17, height: 1.3, color: pal.label)),
                  Text(sub, style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2)),
                ],
              ),
            ),
            Text(
              '${clockMs(x)} → ${clockMs(y)}',
              style: TextStyle(fontSize: 17, color: pal.label2, fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ],
        ),
      );
    }

    Widget arrow(int dir) {
      final can = dir < 0 ? _i > 0 : _i < ss.days - 1;
      return Semantics(
        button: true,
        enabled: can,
        label: dir < 0 ? l('Day before', '前一天') : l('Day after', '后一天'),
        excludeSemantics: true,
        child: Pressable(
          key: ValueKey(dir < 0 ? 'ptPrev' : 'ptNext'),
          scale: .9,
          onTap: () => _go(dir),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Transform.flip(
                flipX: dir < 0,
                child: LineIcon(LineIcon.chev, size: 14, box: 8, stroke: 2, color: can ? pal.label2 : pal.label3.withValues(alpha: .4)),
              ),
            ),
          ),
        ),
      );
    }

    Widget page(int i) {
      final k = addDays(ss.start, i), t = s.prayDayAt(keyToMs(k) + 12 * H);
      final gap = ((keyToMs(k) - keyToMs(dayKey(widget.now))) / D).round();
      final rel = gap == 0
          ? l('Today', '今天')
          : gap == 1
          ? l('Tomorrow', '明天')
          : gap == -1
          ? l('Yesterday', '昨天')
          : gap > 1
          ? l('In $gap days', '$gap 天后')
          : l('${-gap} days ago', '${-gap} 天前');
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          children: [
            Text(
              l('Day ${i + 1}', '第 ${i + 1} 天'),
              key: ValueKey('ptDay-${i + 1}'),
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.3, color: pal.label),
            ),
            Text('${dateLbl(keyToMs(k) + 12 * H, zh)} · $rel', style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2)),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final (pk, ms) in praySix(t))
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          prayName(pk, zh),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, height: 1.3, color: pal.label2),
                        ),
                        Text(
                          clockMs(ms),
                          style: TextStyle(fontSize: 15, height: 1.3, fontWeight: FontWeight.w600, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('This month', '本月')),
        Group(children: [line('ptSuhoor', l('Suhoor ends', '封斋结束'), a.fajr, z.fajr), line('ptIftar', l('Iftar', '开斋'), a.maghrib, z.maghrib)]),
        _gh(context, l('Any day', '任意一天')),
        Container(
          key: const ValueKey('ptAny'),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
          child: Stack(
            children: [
              SizedBox(
                height: 112,
                child: PageView.builder(controller: _pc, itemCount: ss.days, onPageChanged: (i) => setState(() => _i = i), itemBuilder: (c, i) => page(i)),
              ),
              Positioned(left: 0, top: 0, child: arrow(-1)),
              Positioned(right: 0, top: 0, child: arrow(1)),
            ],
          ),
        ),
        Btn(l('Done', '完成'), sec: true, onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}
