// Eid and after (0.196.0, Ramadan mode step 7 of 7; Tengbo picked "A · The moment", 2026-12-10). On Eid day, until
// sunset, Today becomes the moment itself: the new crescent over a dawn sky, "Eid Mubarak", "Ramadan 1448 is
// complete.", the month in three numbers (days kept, to make up, nights ✦), "What's next?" and a quiet way to send Eid
// Mubarak. "What's next?" opens After Ramadan: six days of Shawwal, Monday and Thursday, or back to the everyday plan
// (also in Me while it matters). Nothing here is shared; the numbers are the person's own.
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../core/core.dart';
import '../core/ramadan.dart';
import '../native/haptics.dart';
import '../native/sounds.dart';
import '../state/ram.dart';
import '../state/store.dart';
import '../ui/l10n.dart';
import '../ui/platform_look.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import 'friends_sheets.dart' show FrShare;
import 'me_sheets.dart' show PickRow;
import 'moons.dart' show moShort, MarkRing, moDark;

/// The dawn of Eid: night blue overhead, warm at the horizon (the picked picture's own colours).
const eidSky = [Color(0xFF0D1438), Color(0xFF1F2A5C), Color(0xFFC9876A), Color(0xFFF2C48D)];
const eidMoon = Color(0xFFF3EAD2);

/// Night blue: a day kept by Ramadan (or a sunset fast after it) in the Days calendar (Tengbo picked "B · Night-blue
/// days", 2026-12-10), a little lighter in dark mode so it still reads on a dark card.
Color ramNightOf(Palette pal) => pal.dark ? const Color(0xFF3A4C96) : const Color(0xFF1F2A5C);

/// Every fast that finished the day is a Ramadan or sunset fast (none of the person's own plan).
bool ramNightDay(List<Fast>? l) {
  final done = [for (final f in l ?? const <Fast>[]) if (isDone(f)) f];
  return done.isNotEmpty && done.every((f) => f.plan == 'ramadan' || f.plan == 'sunna');
}

/// Today on Eid day.
class EidMoment extends StatefulWidget {
  final Store s;
  final int now;
  const EidMoment({super.key, required this.s, required this.now});
  @override
  State<EidMoment> createState() => _EidMomentState();
}

class _EidMomentState extends State<EidMoment> {
  // Send Eid Mubarak (0.200.0): to the person's groups when signed in with a group; the share sheet otherwise
  bool _sending = false;
  List<String>? _sentTo;

  Future<void> _send(bool zh) async {
    final s = widget.s, f = s.friends;
    Haptics.play('light');
    if (!f.enabled || !f.signedIn || f.groups.isEmpty) {
      FrShare.share(zh ? '开斋节快乐！🌙' : 'Eid Mubarak! 🌙').catchError((_) {});
      return;
    }
    if (_sending || _sentTo != null) return;
    setState(() => _sending = true);
    final r = await f.eidToGroups(f.today());
    if (!mounted) return;
    setState(() {
      _sending = false;
      _sentTo = r;
    });
    if (r == null) {
      FrShare.share(zh ? '开斋节快乐！🌙' : 'Eid Mubarak! 🌙').catchError((_) {}); // the server could not: the share sheet
    } else {
      Haptics.play('success');
    }
  }

  @override
  void initState() {
    super.initState();
    // the moment plays its chime once per Eid, the first time Today shows it
    final ss = widget.s.ramEidOf(widget.now);
    final p = widget.s.prefs;
    if (ss != null && p != null && p.getString(Store.eidSeenKey) != ss.cal) {
      p.setString(Store.eidSeenKey, ss.cal);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Haptics.play('success');
        Sounds.play('goal');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, zh = Lang.of(context), mq = MediaQuery.of(context);
    String l(String en, String z) => zh ? z : en;
    final ss = s.ramEidOf(widget.now);
    if (ss == null) return const SizedBox.shrink();
    final y = s.ramYear(ss.cal), tl = s.ramTally(ss);
    final reduce = mq.disableAnimations;
    final w = mq.size.width, h = mq.size.height;
    final moonD = math.min(w * .3, 124.0), glowD = moonD * 2.6;
    const white = Color(0xFFFFFFFF);
    Widget stat(String key, int n, String label) => Expanded(
      child: Semantics(
        label: '$n $label',
        excludeSemantics: true,
        child: Column(
          key: ValueKey('eidStat-$key'),
          children: [
            Text(
              '$n',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, height: 1.2, color: white, fontFeatures: [FontFeature.tabularFigures()]),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              strutStyle: const StrutStyle(fontSize: 13, height: 1.3, forceStrutHeight: true),
              style: TextStyle(fontSize: 13, height: 1.3, color: white.withValues(alpha: .68)),
            ),
          ],
        ),
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(statusBarColor: Color(0x00000000), statusBarIconBrightness: Brightness.light, statusBarBrightness: Brightness.dark),
      child: DecoratedBox(
        key: const ValueKey('eidMoment'),
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: eidSky, stops: [0, .45, .88, 1]),
        ),
        child: Stack(
          children: [
            // a few quiet stars in the blue part only
            for (final (x, yy) in const [(.1, .1), (.53, .06), (.76, .08), (.3, .19), (.89, .22), (.18, .31), (.66, .39), (.08, .45), (.84, .49)])
              Positioned(
                left: x * w,
                top: yy * h,
                child: Container(
                  width: 2,
                  height: 2,
                  decoration: BoxDecoration(color: white.withValues(alpha: .55), shape: BoxShape.circle),
                ),
              ),
            Positioned.fill(
              child: Padding(
                // no side padding here: the button brings its own 16 pt margins, the words get theirs below
                padding: EdgeInsets.fromLTRB(0, math.max(mq.padding.top, 14.0) + 24, 0, tabBarRoom(mq) + 12),
                child: Column(
                  children: [
                    const Spacer(flex: 3),
                    // the new crescent, with a soft glow; it fades in once (a plain show with Reduce Motion)
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: reduce ? 1 : 0, end: 1),
                      duration: const Duration(milliseconds: 1400),
                      curve: Curves.easeOutCubic,
                      builder: (c, v, child) => Opacity(
                        opacity: v,
                        child: Transform.translate(offset: Offset(0, 10 * (1 - v)), child: child),
                      ),
                      child: Semantics(
                        image: true,
                        label: l('The new crescent moon', '新月'),
                        child: SizedBox(
                          width: glowD,
                          height: glowD,
                          child: CustomPaint(key: const ValueKey('eidCrescent'), painter: CrescentPainter(moonD / 2)),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        l('Eid Mubarak', '开斋节快乐'),
                        key: const ValueKey('eidTitle'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, height: 1.1, letterSpacing: -1, color: white),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        y != null ? l('Ramadan $y is complete.', '$y 年斋月圆满结束。') : l('Ramadan is complete.', '斋月圆满结束。'),
                        key: const ValueKey('eidSub'),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 17, height: 1.35, color: white.withValues(alpha: .74)),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 40),
                      child: Row(
                        children: [
                          stat('kept', tl.kept, l('days kept', '天守斋')),
                          stat('owe', tl.owe, l('to make up', '待补')),
                          stat('nights', tl.nights, l('nights ✦', '个吉夜 ✦')),
                        ],
                      ),
                    ),
                    const Spacer(flex: 4),
                    SizedBox(
                      width: double.infinity,
                      child: Btn(l('What’s next?', '接下来？'), key: const ValueKey('eidNext'), onTap: () => ramAfterSheet(context, s, ss)),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Pressable(
                        key: const ValueKey('eidSend'),
                        scale: .97,
                        onTap: () => _send(zh),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 44, minWidth: 200),
                          alignment: Alignment.center,
                          child: Text(
                            _sentTo != null
                                ? (_sentTo!.length == 1 ? l('Sent to ${_sentTo!.first} ✓', '已发给“${_sentTo!.first}” ✓') : l('Sent to your groups ✓', '已发给你的小组 ✓'))
                                : _sending
                                ? l('Sending…', '正在发送…')
                                : l('Send Eid Mubarak', '送上开斋节祝福'),
                            key: const ValueKey('eidSendText'),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 17, height: 1.3, color: white.withValues(alpha: .82)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The new crescent of 1 Shawwal, as it hangs low after sunset: lit on its lower right (the sun has just set below it),
/// horns up and to the left, inside a soft glow. [r] is the moon's radius; the glow fills the box.
class CrescentPainter extends CustomPainter {
  final double r;
  const CrescentPainter(this.r);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    canvas.drawCircle(
      c,
      size.width / 2,
      Paint()
        ..shader = RadialGradient(colors: [const Color(0xFFFFFFFF).withValues(alpha: .2), const Color(0x00FFFFFF)])
            .createShader(Rect.fromCircle(center: c, radius: size.width / 2)),
    );
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-math.pi / 7);
    final moon = Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r));
    final cut = Path()..addOval(Rect.fromCircle(center: Offset(-r * .42, 0), radius: r * .9));
    canvas.drawPath(
      Path.combine(PathOperation.difference, moon, cut),
      Paint()
        ..color = eidMoon
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(CrescentPainter o) => o.r != r;
}

/// After Ramadan: one sheet, three choices or none ("Decide later"). [ss] is the season just ended; with none (Me,
/// outside Shawwal) the six days are not offered.
void ramAfterSheet(BuildContext context, Store s, RamSeason? ss) {
  Haptics.play('light');
  var pick = (ss != null ? s.ramAfterFor(ss.cal) : s.ramAfter) ?? (ss != null ? 'six' : 'plan');
  showSheet(context, (c) {
    final zh = Lang.of(c);
    String l(String en, String z) => zh ? z : en;
    final last = ss == null ? null : s.ramShawwalLast(ss);
    final owed = s.ramOwed.isNotEmpty;
    return StatefulBuilder(
      builder: (c, set) {
        Widget row(String v, String title, String sub) => PickRow(
          key: ValueKey('after-$v'),
          title: title,
          sub: sub,
          sel: pick == v,
          onTap: () {
            Haptics.play('select');
            set(() => pick = v);
          },
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHead(
              l('After Ramadan', '斋月之后'),
              lede: l('Many people keep going a little. Pick one, or none. You can change it in Me.', '很多人会再坚持一点。选一个，或者都不选。之后可以在“我的”里改。'),
            ),
            Group(
              margin: EdgeInsets.fromLTRB(16, 0, 16, owed ? 8 : 16),
              children: [
                if (last != null)
                  row(
                    'six',
                    l('Six days of Shawwal', '闪瓦勒月六天'),
                    l('Any six days until ${moShort(last, zh)}, dawn to sunset. Days keeps count.', '截至${moShort(last, zh)}，任选六天，黎明到日落。“日子”里会记下。'),
                  ),
                row('mt', l('Monday and Thursday', '周一和周四'), l('Dawn to sunset, twice a week, until you stop.', '每周两天，黎明到日落，直到你停止。')),
                row('plan', l('Back to my plan', '回到我的计划'), l('${planLabel(s.plan)}, from tonight.', '${planLabel(s.plan)}，从今晚开始。')),
              ],
            ),
            if (owed) Note(l('Days to make up stay in Me until each is done.', '待补的天数会留在“我的”里，直到补完。'), size: 13),
            Btn(
              l('Continue', '继续'),
              key: const ValueKey('afterGo'),
              onTap: () {
                Navigator.of(c).pop();
                s.ramAfterSet(pick, ss?.cal ?? s.ramAfterCal ?? '');
                Haptics.play('success');
              },
            ),
            Btn(l('Decide later', '以后再说'), key: const ValueKey('afterLater'), quiet: true, onTap: () => Navigator.of(c).pop()),
          ],
        );
      },
    );
  });
}

/// Me's value for the answer: "Six days", "Mon and Thu", "My plan", or "Not decided".
String ramAfterWord(String? a, bool zh) => switch (a) {
  'six' => zh ? '六天' : 'Six days',
  'mt' => zh ? '周一和周四' : 'Mon and Thu',
  'plan' => zh ? '我的计划' : 'My plan',
  _ => zh ? '未决定' : 'Not decided',
};

/// The days left to fast six of Shawwal, for tests and Me: none outside Shawwal.
int ramShawwalLeft(Store s, int now) {
  final ss = s.ramShawwalOf(now);
  if (ss == null) return 0;
  return ((keyToMs(s.ramShawwalLast(ss)) - keyToMs(dayKey(now))) / D).round() + 1;
}

/// Days through Shawwal, for someone who chose the six days (0.196.0): six rings, lit as each day is kept, and the last
/// day. Only the person sees it; it never asks or reminds.
class ShawwalCard extends StatelessWidget {
  final Store s;
  final int now;
  const ShawwalCard({super.key, required this.s, required this.now});

  /// Whether Days shows it now.
  static bool on(Store s, int now) {
    if (!s.ramOn || s.care) return false;
    final ss = s.ramShawwalOf(now);
    return ss != null && s.ramAfterFor(ss.cal) == 'six';
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context);
    String l(String en, String z) => zh ? z : en;
    final ss = s.ramShawwalOf(now)!;
    final n = math.min(6, s.ramSixCount(ss)), last = s.ramShawwalLast(ss);
    return Container(
      key: const ValueKey('shawwalCard'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(l('Six days of Shawwal', '闪瓦勒月六天'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: pal.label)),
              ),
              Text(l('$n of 6', '$n/6'), key: const ValueKey('shawwalN'), style: TextStyle(fontSize: 15, color: pal.label2, fontFeatures: const [FontFeature.tabularFigures()])),
            ],
          ),
          const SizedBox(height: 12),
          ExcludeSemantics(
            child: Row(
              children: [
                for (var i = 0; i < 6; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  MarkRing(
                    mark: i < n ? 'kept' : 'open',
                    size: 32,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: i < n ? pal.moon : moDark(pal)),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            l('Any day until ${moShort(last, zh)}. Only you can see this.', '截至${moShort(last, zh)}，任选哪天都可以。只有你自己看得到。'),
            style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2),
          ),
        ],
      ),
    );
  }
}
