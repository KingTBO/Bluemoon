// 轻伴's "身体此刻" (0.288.0; Tengbo, 2026-12-21: "这个身体的stages 我觉得现在我们做的还不够好 还不够清晰 … 点那个印记的时候
// 弹窗可以看到完整信息 但是我们现在这个信息 我觉得不是完整的 我们需要更多的information来back up", picked "甲 一段一页" from
// pictures). One page per stage: a row of this fast's seals on top, the same ones that float round Today's moon, and
// under it the stage that was tapped, told in full: the hours it usually takes, when this fast comes to it, what the
// body does, what a person may notice, what she can do, and where that comes from. A swipe sideways turns the page. The
// picture of where the energy comes from stays, below the page.
//
// The same limits as "Your body now" everywhere: information, never a score; "加快", never "开始"; no calories and no
// numbers read off the body; a stage beyond the plan is never listed; Care mode has no such sheet.
//
// Bluemoon's too since 0.314.0 (Tengbo, 2026-12-25, of the Today that had come over without it: "why the body stages
// are not updated tho?"), behind newStages (lib/core/edition.dart): the same pages in English or 中文 by the app's
// language ([enStage] beside [cnStage]), on the phone's own sheet with the body's warm orange. The paper, the seal red
// and the name in Song stay 轻伴's season. Its sheet of before is still in body_sheet.dart, behind that switch.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../core/core.dart';
import '../core/edition.dart';
import '../core/now.dart';
import '../state/store.dart';
import '../ui/body_signs.dart';
import '../ui/fmt.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/sky.dart';
import '../ui/spring_look.dart';
import '../ui/theme.dart';
import 'body_sheet.dart';
import 'friends_sky_cn.dart' show cnSong;

/// What a stage's page says under its name: what the body does, what a person may notice and what she can do. `src`
/// names the studies each page rests on; it is not shown on the page since 0.290.1 (Tengbo: "那个出处 都去掉 …
/// 总结 一句话") and stays here so every claim keeps its source for whoever reviews the words. The sheet's foot says
/// once that this is general knowledge, with the studies' full names behind 参考资料. Chen reads these before they change.
const cnStage = <String, ({String what, String feel, List<String> todo, String src})>{
  'digest': (
    what: '胃和肠正在消化上一餐。血糖升高，胰岛素跟着升高，把糖送进细胞，用不完的先存进肝脏和肌肉。这一段身体在“存”，还没有开始“用”。',
    feel: '饱腹感还在。这时不会有什么特别的感觉。',
    todo: ['随时都可以喝水。', '不用特别做什么，照常生活就好。'],
    src: 'Cahill，2006',
  ),
  'settle': (
    what: '消化逐渐结束，血糖和胰岛素回到平时的水平。胰岛素低下来以后，身体才方便取用储存的能量：这是从“存”转向“用”的一段。',
    feel: '通常没什么感觉。可能有一点轻微的饿，自己会过去。',
    todo: ['这一段多半在睡觉或忙别的，照常就好。', '有点饿就先喝杯水，等一会儿再看。'],
    src: 'Cahill，2006',
  ),
  'sugar': (
    what: '没有食物进来，肝脏放出储存的糖（糖原），让血糖保持平稳，大脑照常工作。脂肪也开始多放出一些。',
    feel: '饥饿感常在平时吃饭的时间出现，一小时左右会自己减轻。可能会更容易想到吃的。',
    todo: ['喝水。', '饿的时候找点事做，等它自己过去。'],
    src: 'Cahill，2006；Natalucci 等，2005',
  ),
  'switch': (
    what: '这一段脂肪释放加快，更多的能量来自脂肪。肝脏里储存的糖还剩不少，酮体才刚开始上升。研究里把这叫作“代谢切换”，多数人在 12 小时之后逐渐发生，早晚因上一餐和活动量而不同。',
    feel: '饥饿感一阵一阵，会过去。精力可能有一阵低落，之后恢复。',
    todo: ['多喝水。', '头晕、心慌或很不舒服，就结束断食，随时都可以。'],
    src: 'Anton 等，2018；Klein 等，1993；Browning 等，2012',
  ),
  'fat': (
    what: '脂肪成为主要燃料。肝脏把一部分脂肪变成酮体，酮体继续上升，这就是“新燃料”。',
    feel: '饥饿感往往一阵一阵，而不是越来越重。呼出的气可能有一点特别的味道（那是酮体）；最初几次长时间断食可能有轻微头痛。',
    todo: ['多喝水。', '累了就坐下休息，不用硬撑。', '不舒服就结束断食，随时都可以。'],
    src: 'Cahill，2006；Browning 等，2012；Anderson，2015；Finnell 等，2018',
  ),
  'long': (
    what: '酮体为大脑提供更多能量，身体也会自己制造仍然需要的糖。这一段因人而异，更要听身体的。',
    feel: '可能会疲倦、头痛、站起来时头晕或睡不好。',
    todo: ['多喝水，头晕时在水里加一点点盐。', '站起来慢一点，累了就坐下。', '不见好就结束断食。结束后先少量、慢慢吃。'],
    src: 'Cahill，2006；Finnell 等，2018',
  ),
};

/// The one line at the sheet's foot, in place of a source on every page (Tengbo, 2026-12-22: "以上仅为一般知识
/// 不涉及医疗建议 断食阶段因人而异 就是要依据自己的身体条件来看").
const cnBodyNote = '以上仅为一般知识，不涉及医疗建议。断食的阶段因人而异，请依据自己的身体状况来看。';

/// The studies behind the pages, shown under 参考资料 when it is opened.
/// The review of cell clean-up (Bagherniya 2018) left the list in 0.305.1 with the paragraph it stood behind: the sheet
/// no longer speaks of 细胞自噬 at all (Tengbo, 2026-12-24: "把这个删了 也没有依据和事例").
const cnBodyRefs = 'Anton et al., Obesity, 2018；Cahill, Annu. Rev. Nutr., 2006；Browning et al., J. Lipid Res., 2012；Klein et al., Am. J. Physiol., 1993；Natalucci et al., Eur. J. Endocrinol., 2005；Anderson, Obesity, 2015；Finnell et al., BMC Complement. Altern. Med., 2018。';

/// The same pages in English, for Bluemoon (0.314.0). They say what the 中文 says, built on the English the sheet
/// already had (`nowTx`'s `t` and `m`, body_sheet.dart): "speeds up", never "starts"; no calories, no weight, no
/// number read off the body; ending the fast is always an option and never a failure. `src` as in [cnStage].
const enStage = <String, ({String what, String feel, List<String> todo, String src})>{
  'digest': (
    what: 'Your stomach and gut are digesting your last meal. Blood sugar rises and insulin rises with it, moving sugar into your cells. What is not needed yet is stored in your liver and muscles. In this stretch your body is storing, not yet using.',
    feel: 'Comfortably full. There is nothing special to notice yet.',
    todo: ['Water is fine at any time.', 'Nothing special to do. Carry on with your day.'],
    src: 'Cahill, 2006',
  ),
  'settle': (
    what: 'Digestion winds down, and blood sugar and insulin drift back to their resting levels. Once insulin is low, your body can draw on the energy it stored more easily: this is the turn from storing to using.',
    feel: 'Usually nothing. A light hunger may come and pass on its own.',
    todo: ['You are mostly asleep or busy in this stretch. Carry on as usual.', 'A little hungry? Drink a glass of water and give it a while.'],
    src: 'Cahill, 2006',
  ),
  'sugar': (
    what: 'With no food coming in, your liver releases the sugar it stored (glycogen) to keep your blood sugar steady, so your brain works as usual. A little more fat is released too.',
    feel: 'Hunger often comes around your usual mealtimes and eases by itself within an hour or so. Your thoughts may turn to food.',
    todo: ['Drink water.', 'When hunger comes, find something to do and let it pass.'],
    src: 'Cahill, 2006; Natalucci et al., 2005',
  ),
  'switch': (
    what: 'Fat release speeds up in this stretch, so more of your energy comes from fat. Your liver still holds a good part of its sugar, and ketones are only starting to rise. Researchers call this the “metabolic switch”. For most people it comes gradually after about 12 hours, earlier or later with your last meal and how active you are.',
    feel: 'Hunger comes in waves and passes. Energy can dip for a while and come back.',
    todo: ['Drink plenty of water.', 'Dizzy, a racing heart, or feeling really unwell? End the fast. You can at any time.'],
    src: 'Anton et al., 2018; Klein et al., 1993; Browning et al., 2012',
  ),
  'fat': (
    what: 'Fat is now the main fuel. Your liver turns part of it into ketones, and ketones keep rising. That is the “new fuel”.',
    feel: 'Hunger tends to come in waves rather than build. Your breath may smell a little different (that is the ketones), and a mild headache can come in your first long fasts.',
    todo: ['Drink plenty of water.', 'Tired? Sit down and rest. There is no need to push through.', 'If you feel unwell, end the fast. You can at any time.'],
    src: 'Cahill, 2006; Browning et al., 2012; Anderson, 2015; Finnell et al., 2018',
  ),
  'long': (
    what: 'Ketones now supply more of your brain’s energy, and your body makes the sugar it still needs. This stretch differs from person to person, so listen to your body even more.',
    feel: 'You may feel tired, get a headache, feel light-headed when you stand up, or sleep poorly.',
    todo: ['Drink plenty of water, with a pinch of salt if you feel light-headed.', 'Stand up slowly, and sit down when you are tired.', 'If it does not pass, end the fast. Afterwards eat a little, slowly, at first.'],
    src: 'Cahill, 2006; Finnell et al., 2018',
  ),
};

/// [cnBodyNote] in English.
const enBodyNote = 'General information, not medical advice. The stages of a fast differ from person to person, so go by your own body.';

/// [cnBodyRefs] in English: the same studies, under "Sources".
const enBodyRefs = 'Anton et al., Obesity, 2018; Cahill, Annu. Rev. Nutr., 2006; Browning et al., J. Lipid Res., 2012; Klein et al., Am. J. Physiol., 1993; Natalucci et al., Eur. J. Endocrinol., 2005; Anderson, Obesity, 2015; Finnell et al., BMC Complement. Altern. Med., 2018.';

/// One stage's own line for this fast, by her clock: when she came to it, passed it, or will come to it. The stage's
/// page says it, and so does Today's card while its seal is held (0.290.0).
String cnStageOwn(int i, {required int start, required double elH, required int t, bool zh = true}) {
  final b = body[i], now = bodyStage(elH);
  int at(int j) => start + body[j].from * H;
  // Bluemoon's Today says the same while a seal is held (0.311.0), in English
  if (!zh) {
    String when(int ms) => dayKey(ms) == dayKey(t) ? clockMs(ms) : nearTxt(ms, t, false);
    if (i == now) return i == 0 ? 'Started ${when(at(0))} · ${durTxt(elH, false)} so far' : 'Since about ${when(at(i))} · ${durTxt(elH - b.from, false)} so far';
    if (i < now) return '${when(at(i))} to about ${dayKey(at(i + 1)) == dayKey(at(i)) ? clockMs(at(i + 1)) : when(at(i + 1))} · behind you';
    return 'About ${when(at(i))} · in ${durTxt(b.from - elH, false)}';
  }
  String when(int ms) => dayKey(ms) == dayKey(t) ? clockMs(ms) : nearTxt(ms, t, true);
  // a stage's hour is never exact: "约 06:58 " today, "昨晚 22:58 前后" on another day
  String near(int ms, String about) => dayKey(ms) == dayKey(t) ? '$about ${clockMs(ms)} ' : '${nearTxt(ms, t, true)} 前后';
  if (i == now) return i == 0 ? '${when(at(0))} 开始断食，已经 ${durTxt(elH, true)}' : '${near(at(i), '约')}进入这一段，已经 ${durTxt(elH - b.from, true)}';
  // the day is named once when both ends are on it ("昨晚 19:58 到 23:58")
  if (i < now) return '${when(at(i))} 到 ${dayKey(at(i + 1)) == dayKey(at(i)) ? clockMs(at(i + 1)) : when(at(i + 1))} 前后，这一段已经走过';
  return '${near(at(i), '大约')}到这一段，还有 ${durTxt(b.from - elH, true)}';
}

/// A stage's line before any fast has begun (0.325.0, 轻伴's Days before the first fast): when she would come to it,
/// counted from the time she usually starts, or from now where she gave none. No "now", nothing passed.
String cnStageAhead(int i, {required int start, bool fromNow = false, bool zh = true}) {
  final at = start + body[i].from * H, same = dayKey(at) == dayKey(start);
  if (!zh) {
    final from = fromNow ? 'Starting now' : 'Starting at ${clockMs(start)}';
    return i == 0 ? '$from, a fast begins here' : '$from, about ${clockMs(at)}${same ? '' : ' the next day'}';
  }
  final from = fromNow ? '现在开始的话' : '${clockMs(start)} 开始的话';
  return i == 0 ? '$from，一开始就是这一段' : '$from，大约${same ? '' : '次日'} ${clockMs(at)} 到这一段';
}

/// "通常在断食的第 12 到 18 小时": the hours a stage usually takes, the same for everyone.
String cnStageHours(BodyStage b, {bool zh = true}) => !zh
    ? (b.to == null ? 'Usually after hour ${b.from} of a fast' : 'Usually hours ${b.from} to ${b.to} of a fast')
    : b.to == null ? '通常在断食的第 ${b.from} 小时以后' : '通常在断食的第 ${b.from} 到 ${b.to} 小时';

/// The sheet's colours: the season's paper when Today is on paper (cream by day, warm ink at night, the light page's
/// roles kept: one ink for the words, seal red for what is lit), the system's sheet with the body's warm orange otherwise.
class CnBodyLook {
  final Color bg, card, ink, ink2, lit, litInk, onLit, hair, tile, ahead;
  final bool paper, dark;
  const CnBodyLook({required this.bg, required this.card, required this.ink, required this.ink2, required this.lit, required this.litInk, required this.onLit, required this.hair, required this.tile, required this.ahead, required this.paper, required this.dark});

  static const _day = CnBodyLook(
    bg: Color(0xFFFBF6EC),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF2A221C),
    ink2: Color(0xFF6B5E52),
    lit: SpringColors.seal,
    litInk: SpringColors.seal,
    onLit: Color(0xFFFBF6EC),
    hair: Color(0x2BB7312C),
    tile: Color(0x14B7312C),
    ahead: Color(0xFFB9AE9B),
    paper: true,
    dark: false,
  );
  static const _night = CnBodyLook(
    bg: SpringColors.nightPaper,
    card: Color(0xFF302A22),
    ink: SpringColors.nightInk,
    ink2: Color(0xFFA69C8C),
    lit: SpringColors.nightSeal,
    litInk: SpringColors.nightSeal,
    onLit: SpringColors.nightPaper,
    hair: Color(0x1FF3EBDD),
    tile: Color(0x14F3EBDD),
    ahead: Color(0xFF6E655A),
    paper: true,
    dark: true,
  );

  factory CnBodyLook.of(SkyTheme sky, Palette p) {
    if (sky.paper) return sky.dark ? _night : _day;
    final fc = FuelColors(p.dark);
    return CnBodyLook(bg: p.bg, card: p.card, ink: p.label, ink2: p.label2, lit: fc.fat, litInk: fc.fatInk, onLit: fc.onFat, hair: p.label3.withValues(alpha: .5), tile: p.fill, ahead: p.label3, paper: false, dark: p.dark);
  }

  /// The same for a sheet opened from Days where its paper is light or dark as the phone is and not as the sky (0.327.0):
  /// since 0.335.0 only with Increase Contrast.
  factory CnBodyLook.days(SkyTheme sky, Palette p) => sky.paper ? (p.dark ? _night : _day) : CnBodyLook.of(sky, p);

  SheetLook get sheet => (bg: bg, ink: ink, grab: paper ? ahead : hair);

  /// A sheet built from the shared parts (its head, groups and buttons) in these colours: on the season's paper they
  /// take the paper's, and on an everyday page the sheet is the phone's own, as this one is (0.309.0: 你的计划 and
  /// 月亮和太阳, which stood grey-white and yellow over the paper).
  Widget wrap(Widget child) => paper ? PaletteScope(palette: _PaperPalette(this), child: child) : child;
}

class _PaperPalette extends Palette {
  final CnBodyLook k;
  _PaperPalette(this.k) : super(k.dark);
  @override
  Color get bg => k.bg;
  @override
  Color get card => k.card;
  @override
  Color get label => k.ink;
  @override
  Color get label2 => k.ink2;
  @override
  Color get label3 => k.ahead;
  @override
  Color get fill => k.tile;
  @override
  Color get fill2 => k.tile;
  @override
  Color get separator => k.hair;
  @override
  Color get link => k.litInk;
  @override
  Color get tint => k.lit;
  @override
  Color get onTint => k.onLit;
  @override
  bool operator ==(Object other) => other is _PaperPalette && other.k.dark == k.dark;
  @override
  int get hashCode => k.dark.hashCode;
}

/// The fuel picture on paper: fat is the seal's red, sugar and the last meal two warm greys.
class _PaperFuel extends FuelColors {
  final CnBodyLook k;
  const _PaperFuel(this.k) : super(false);
  @override
  bool get dark => k.dark;
  @override
  Color get fat => k.lit;
  @override
  Color get fatInk => k.litInk;
  @override
  Color get onFat => k.onLit;
  @override
  Color get fatAhead => k.dark ? const Color(0xFF7A3A2A) : const Color(0xFFE9B9B0);
  @override
  Color get sugar => k.dark ? const Color(0xFF7A7064) : const Color(0xFFC6BBA8);
  @override
  Color get sugarAhead => k.dark ? const Color(0xFF4C453C) : const Color(0xFFDDD5C6);
  @override
  Color get meal => k.dark ? const Color(0xFF4C453C) : const Color(0xFFE6DFD0);
  @override
  Color get mealAhead => k.dark ? const Color(0xFF3A342C) : const Color(0xFFF0EADD);
}

/// Opens 轻伴's sheet, on the page of the stage [at] (a stage's id; the stage now when null or not one this fast shows).
void cnNowSheet(BuildContext context, Store s, {String? at}) {
  final look = CnBodyLook.of(SkyScope.of(context), Palette.of(context));
  showSheet(context, (c) => CnNowSheet(s: s, look: look, at: at), look: look.sheet);
}

/// The same pages for a fast that has not begun (0.325.0; Tengbo, 2026-12-27, of a new user's first day: "这个app对她来说
/// 就是空的 … 不要给人感觉就是 哦没了", picked "丙 两样都要"): 轻伴's Days lays her first fast out ahead, and a tap on a stage
/// opens its page here. [start] is when it would begin, [goalH] her plan; nothing is "now" and nothing has passed.
/// Never in Care mode, which has no stages, and only stages inside the plan as always.
void cnStagesAhead(BuildContext context, Store s, {required String at, required int start, required double goalH, bool fromNow = false}) {
  if (s.care) return;
  final look = CnBodyLook.of(SkyScope.of(context), Palette.of(context));
  showSheet(context, (c) => CnNowSheet(s: s, look: look, at: at, ahead: (start: start, goalH: goalH, fromNow: fromNow)), look: look.sheet);
}

/// The same under a finger (Today's swipe up).
SheetPull? cnPullNowSheet(BuildContext context, Store s) {
  final look = CnBodyLook.of(SkyScope.of(context), Palette.of(context));
  return SheetPull.start(context, (c) => CnNowSheet(s: s, look: look), look: look.sheet);
}

class CnNowSheet extends StatefulWidget {
  final Store s;
  final CnBodyLook look;
  final String? at;

  /// A fast that has not begun, shown ahead ([cnStagesAhead]); a running fast always wins over it.
  final ({int start, double goalH, bool fromNow})? ahead;
  const CnNowSheet({super.key, required this.s, required this.look, this.at, this.ahead});
  @override
  State<CnNowSheet> createState() => _CnNowSheetState();
}

class _CnNowSheetState extends State<CnNowSheet> with SingleTickerProviderStateMixin {
  int? _sel;
  double _dx = 0;
  late final AnimationController _draw = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  bool _started = false;
  bool _refs = false; // the studies' names at the foot, shown only when she asks for them
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    final i = body.indexWhere((b) => b.id == widget.at);
    if (i >= 0) _sel = i;
    // "now" moves while the sheet is open
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      _draw.value = 1;
    } else {
      _draw.forward();
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _draw.dispose();
    super.dispose();
  }

  static const _tab = [FontFeature.tabularFigures()];

  @override
  Widget build(BuildContext context) {
    final k = widget.look, run = widget.s.cur, ah = widget.ahead;
    if (run == null && ah == null) return const SizedBox.shrink();
    // before any fast (0.325.0): the plan laid out from when it would start
    final ahead = run == null;
    final cur = (start: run?.start ?? ah!.start, goalH: run?.goalH ?? ah!.goalH);
    // 轻伴 is 中文 only; Bluemoon's pages follow the app's language
    final zh = isChina || Lang.of(context), z = zh ? 1 : 0;
    String l(String en, String zz) => zh ? zz : en;
    final reduce = MediaQuery.of(context).disableAnimations;
    final t = Now.ms(), elH = ahead ? 0.0 : math.max(0.0, (t - cur.start) / H), now = ahead ? -1 : bodyStage(elH), n = bodyShown(elH, cur.goalH);
    final sel = (_sel ?? math.max(now, 0)).clamp(0, n - 1);
    int at(int i) => cur.start + body[i].from * H;
    String when(int ms) => ahead
        ? (dayKey(ms) == dayKey(cur.start) ? clockMs(ms) : l('${clockMs(ms)} the next day', '次日 ${clockMs(ms)}'))
        : (dayKey(ms) == dayKey(t) ? clockMs(ms) : nearTxt(ms, t, zh));
    final goalMs = cur.start + (cur.goalH * H).round();
    void go(int i) {
      if (i < 0 || i >= n || i == sel) return;
      setState(() => _sel = i);
    }

    // ----- the row of seals -----
    Widget seal(int i) {
      final isNow = i == now, done = i < now, id = body[i].id;
      if (isNow) {
        return Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: k.lit, width: 2)),
          child: Container(
            width: 31,
            height: 31,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: k.lit),
            child: StageSign(id, size: 18, color: k.onLit),
          ),
        );
      }
      return Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: done ? k.lit : k.bg, border: done ? null : Border.all(color: k.ahead, width: 1.5)),
        child: StageSign(id, size: 16, color: done ? k.onLit : k.ink2),
      );
    }

    final steps = Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: CustomPaint(
        painter: _StepRail(n: n, now: now, lit: k.lit, rest: k.ahead.withValues(alpha: .55)),
        child: Row(
          key: const ValueKey('cnSteps'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < n; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == sel,
                  label: '${nowTx[body[i].id]!.n[z]}${l(', ', '，')}${ahead ? '' : '${i == now ? l('now', '现在') : (i < now ? l('passed', '已过') : l('not yet', '还没到'))}${l(', ', '，')}'}${when(at(i))}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: ValueKey('cnStep$i'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => go(i),
                    child: Column(children: [
                      SizedBox(height: 44, child: Center(child: seal(i))),
                      const SizedBox(height: 2),
                      Text(
                        clockMs(at(i)),
                        maxLines: 1,
                        style: TextStyle(fontSize: 12, height: 1.3, fontWeight: i == sel ? FontWeight.w700 : FontWeight.w500, color: i == sel ? k.ink : k.ink2, fontFeatures: _tab),
                      ),
                      const SizedBox(height: 5),
                      AnimatedContainer(
                        duration: Duration(milliseconds: reduce ? 0 : 180),
                        width: 18,
                        height: 3,
                        decoration: BoxDecoration(color: i == sel ? k.lit : k.lit.withValues(alpha: 0), borderRadius: BorderRadius.circular(2)),
                      ),
                    ]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    // ----- one stage, in full -----
    Widget page(int i) {
      final b = body[i], tx = (zh ? cnStage : enStage)[b.id]!, isNow = i == now, done = i < now;
      final endH = math.min(b.to?.toDouble() ?? double.infinity, cur.goalH), bar = isNow && elH < endH && endH > b.from;
      final endMs = cur.start + (endH * H).round(), toGoal = endH == cur.goalH;
      final own = ahead ? cnStageAhead(i, start: cur.start, fromNow: ah!.fromNow, zh: zh) : cnStageOwn(i, start: cur.start, elH: elH, t: t, zh: zh);
      final secHead = TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w600, color: k.ink2);
      final secBody = TextStyle(fontSize: 15, height: 1.5, color: k.ink);
      Widget sec(String title, Widget child, {bool first = false}) => Padding(
            padding: EdgeInsets.only(top: first ? 0 : 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: secHead), const SizedBox(height: 3), child]),
          );
      return Padding(
        key: ValueKey('cnPage$i'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            // before any fast nothing is now, passed or still to come, so the page says only the stage's usual hours
            if (!ahead) ...[
              Container(
                key: const ValueKey('cnChip'),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(color: isNow ? k.lit : k.tile, borderRadius: BorderRadius.circular(999)),
                child: Text(isNow ? l('Now', '现在') : (done ? l('Passed', '已过') : l('Not yet', '还没到')), style: TextStyle(fontSize: 12, height: 1.3, fontWeight: FontWeight.w600, color: isNow ? k.onLit : k.ink2)),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(child: Text(cnStageHours(b, zh: zh), key: const ValueKey('cnHours'), style: TextStyle(fontSize: 13, height: 1.3, color: k.ink2, fontFeatures: _tab))),
          ]),
          const SizedBox(height: 10),
          Text(
            nowTx[b.id]!.n[z],
            key: const ValueKey('cnName'),
            style: TextStyle(fontFamily: k.paper ? cnSong : null, fontSize: 28, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: k.paper ? 1 : -.3, color: k.ink),
          ),
          const SizedBox(height: 4),
          Text(own, key: const ValueKey('cnOwn'), style: TextStyle(fontSize: 15, height: 1.4, color: k.ink2, fontFeatures: _tab)),
          if (bar) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                key: const ValueKey('bodyBar'),
                height: 6,
                child: Stack(children: [
                  Positioned.fill(child: ColoredBox(color: k.tile)),
                  FractionallySizedBox(widthFactor: ((elH - b.from) / (endH - b.from)).clamp(0.0, 1.0), heightFactor: 1, child: ColoredBox(color: k.lit)),
                ]),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: Wrap(key: const ValueKey('bodyBarEnds'), alignment: WrapAlignment.spaceBetween, spacing: 8, runSpacing: 2, children: [
                Text(when(at(i)), style: TextStyle(fontSize: 13, height: 1.3, color: k.ink2, fontFeatures: _tab)),
                Text(toGoal ? l('Goal ${when(goalMs)}', '目标 ${when(goalMs)}') : l('Next about ${when(endMs)}', '下一段约 ${when(endMs)}'), style: TextStyle(fontSize: 13, height: 1.3, color: k.ink2, fontFeatures: _tab)),
              ]),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            key: const ValueKey('cnText'),
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            decoration: BoxDecoration(color: k.card, borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              sec(l('What your body is doing', '身体在做什么'), Text(tx.what, style: secBody), first: true),
              sec(l('You may notice', '你可能会感觉到'), Text(tx.feel, style: secBody)),
              sec(
                l('What you can do', '可以怎么做'),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final d in tx.todo)
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 9, right: 9),
                        child: Container(width: 5, height: 5, decoration: BoxDecoration(color: k.lit, shape: BoxShape.circle)),
                      ),
                      Expanded(child: Text(d, style: secBody)),
                    ]),
                ]),
              ),
            ]),
          ),
        ]),
      );
    }

    // ----- where the energy comes from -----
    final fc = k.paper ? _PaperFuel(k) : FuelColors(k.dark);
    final span = math.max(cur.goalH, elH);
    final f = fuelAt(elH);
    final parts = [(v: f.meal, en: 'your last meal', zh: '上一餐'), (v: f.sugar, en: 'sugar', zh: '糖'), (v: f.fat, en: 'fat', zh: '脂肪')]..sort((a, b) => b.v.compareTo(a.v));
    final cs = (MediaQuery.textScalerOf(context).scale(100) / 100).clamp(1.0, 1.35);
    final ticks = [
      for (final h in fuelTicks(cur.goalH, span)) (h: h, txt: clockMs(cur.start + (h * H).round()), cap: h == 0 ? l('Start', '开始') : (h == cur.goalH ? l('Goal', '目标') : '')),
    ];
    Widget legend(Color c, String s) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(s, style: TextStyle(fontSize: 12, height: 1.3, color: k.ink2)),
        ]);
    final fuel = Container(
      key: const ValueKey('bodyHero'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: k.card, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l('Where your energy comes from', '能量从哪里来'), style: TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w600, color: k.ink2)),
        const SizedBox(height: 10),
        Semantics(
          label: ahead
              ? l('A rough picture of your energy over a fast: your last meal first, then sugar, then more and more fat.', '能量来源示意：先是上一餐，然后是糖，脂肪越来越多。')
              : l('A rough picture of your energy now: mostly ${parts[0].en}, then ${parts[1].en}.', '能量来源示意：现在主要是${parts[0].zh}，其次是${parts[1].zh}。'),
          image: true,
          child: ExcludeSemantics(
            child: AnimatedBuilder(
              animation: _draw,
              builder: (context, _) => CustomPaint(
                key: const ValueKey('fuelPicture'),
                size: Size(double.infinity, FuelPainter.heightFor(cs)),
                painter: FuelPainter(span: span, nowH: ahead ? -1 : elH, reveal: Curves.easeOutCubic.transform(_draw.value), fc: fc, ink: k.ink, ink2: k.ink2, knob: k.card, nowTxt: l('Now', '现在'), ticks: ticks, ts: cs, flame: !ahead && flameAt(elH, cur.goalH) != null),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        ExcludeSemantics(child: Wrap(spacing: 14, runSpacing: 4, children: [legend(fc.meal, l('Last meal', '上一餐')), legend(fc.sugar, l('Sugar', '糖')), legend(fc.fat, l('Fat', '脂肪'))])),
        const SizedBox(height: 10),
        Text(l('A rough picture of where your energy comes from. Bodies differ, and this is not a measurement.', '能量来源的大致示意。因人而异，并非测量。'), style: TextStyle(fontSize: 13, height: 1.4, color: k.ink2)),
      ]),
    );

    Widget note(String s, {Key? key}) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Text(s, key: key, style: TextStyle(fontSize: 13, height: 1.4, color: k.ink2)),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 9, 6),
        child: Row(children: [
          Expanded(child: Text(ahead ? l('Your body on a fast', '断食时的身体') : l('Your body now', '身体此刻'), key: const ValueKey('cnTitle'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.2, color: k.ink, letterSpacing: -.3))),
          Semantics(
            button: true,
            label: l('Close', '关闭'),
            child: GestureDetector(
              key: const ValueKey('cnClose'),
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).pop(),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: k.tile, shape: BoxShape.circle),
                    child: LineIcon(LineIcon.close, size: 18, stroke: 2.2, color: k.ink2),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
      steps,
      // a swipe sideways turns the page; the sheet's own scrolling and its pull down keep the vertical drags
      GestureDetector(
        key: const ValueKey('cnPages'),
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) => _dx = 0,
        onHorizontalDragUpdate: (d) => _dx += d.delta.dx,
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (_dx < -40 || v < -300) {
            go(sel + 1);
          } else if (_dx > 40 || v > 300) {
            go(sel - 1);
          }
        },
        // Reduce Motion: the page is simply the other one
        child: reduce
            ? page(sel)
            : AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous.map((w) => Positioned(left: 0, right: 0, top: 0, child: w)), ?current]),
                  child: page(sel),
                ),
              ),
      ),
      fuel,
      note(zh ? cnBodyNote : enBodyNote, key: const ValueKey('cnNote')),
      // the studies, for whoever wants them: one quiet row that unfolds, never on the pages themselves
      Align(
        alignment: Alignment.centerLeft,
        child: Semantics(
          button: true,
          expanded: _refs,
          label: l('Sources', '参考资料'),
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('cnRefs'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _refs = !_refs),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(l('Sources', '参考资料'), style: TextStyle(fontSize: 13, height: 1.4, color: k.ink2)),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 12,
                    child: Center(
                      child: _refs
                          ? LineIcon(LineIcon.chevUp, size: 12, box: 14, stroke: 2, color: k.ink2)
                          : LineIcon(LineIcon.chevDown, size: 9, box: 12, stroke: 2.2, color: k.ink2),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
      if (_refs) note(zh ? cnBodyRefs : enBodyRefs, key: const ValueKey('cnRefList')),
    ]);
  }
}

/// The line the seals stand on: lit as far as the stage now, quiet beyond it.
class _StepRail extends CustomPainter {
  final int n, now;
  final Color lit, rest;
  _StepRail({required this.n, required this.now, required this.lit, required this.rest});
  @override
  void paint(Canvas canvas, Size size) {
    if (n < 2) return;
    final w = size.width / n;
    for (var i = 0; i < n - 1; i++) {
      // from this seal's rim to the next one's, so the line never shows through a hollow seal
      final a = w * (i + .5) + (i == now ? 23 : 17), b = w * (i + 1.5) - (i + 1 == now ? 23 : 17);
      if (b <= a) continue;
      canvas.drawLine(
        Offset(a, 22),
        Offset(b, 22),
        Paint()
          ..color = i < now ? lit : rest
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_StepRail o) => o.n != n || o.now != now || o.lit != lit || o.rest != rest;
}
