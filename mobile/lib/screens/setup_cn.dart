part of 'setup.dart';

// 轻伴's own setup (0.278.0; Tengbo, 2026-12-20, plan B for the China launch: "onboarding现在最大最大最大的问题 就是他的布局
// 和颜色 … 整体不居中 很奇怪", and the plan page "极度地拥挤"). He settled it over three rounds of pictures and his own
// Figma sketch; the rules:
//  - His layout on every page: Back and the moon at the top (the moon stays the progress: "通过月亮来一步步完成到整个月亮
//    结束"), a large centred title with one line under it, the choices starting at the same height whatever the
//    title's length, rows as outlined pills 24 pt from the sides, one ink button 240 wide in the middle, and a 44 pt
//    place under it that is kept even when empty, so the button never moves between pages.
//  - One question a page: the plan is three pages (断过食吗, 多久, 几点) and the starting point three (生日, 体重, 目标).
//  - Each thing with the control that suits it (he found an arc for everything "太单一"): how long and what time on the
//    arc ruler of Today (lib/ui/ruler.dart), weights on a straight ruler, the birthday on the wheel.
//  - Colours: in 节后轻断季 cream paper and ink, with seal red only on the moon, the checks and the ruler's mark (no
//    red buttons, no corner 窗花 on the question pages); every other day the sky of Today's evening on every page,
//    with a black button (the grey page with a yellow button is gone).
//  - The first page: in the season the 窗花 月与梅 whole and as wide as the page allows ("甲 月与梅再刻，整朵放大";
//    he first picked it cut by the top of the screen, which lost half the moon); every other day the same sky as the
//    questions with the moon waiting ("天色").
// Since 0.312.0 these are Bluemoon's pages too (Tengbo, 2026-12-24, asked whether Bluemoon should get 轻伴's new
// onboarding and Today: "yes both. Lets do it"), behind newSetup (lib/core/edition.dart), in English or 中文 by the
// app's language. Only 轻伴 has the season's paper, 性别 and the takeout page; only Bluemoon has "Ramadan" among the
// reasons, the language switch and the page that brings fasts from another app. What the answers mean, and every rule
// about plans (13:11 for someone new, 18:6 and 20:4 open as Advanced with their line, Care mode, the line under 12
// hours), is the same as before; only where they are asked moved.

/// A child of a 轻伴 step that runs from one side of the screen to the other (a ruler).
class _Bleed extends StatelessWidget {
  final Widget child;
  const _Bleed(this.child);
  @override
  Widget build(BuildContext context) => child;
}

/// What each answer to "why" is drawn as (Phosphor, lib/ui/ph.dart): one picture for one meaning, so the daily rhythm
/// is a bed and no longer a clock (the clock is the usual start time), and the late snack a cookie.
const _cnWhyIcon = {'lose': Ph.scale, 'rhythm': Ph.bed, 'snack': Ph.cookie, 'habit': Ph.plant, 'balance': Ph.smiley};

/// What fills a choice that is not picked: in 轻伴 nothing, only its ink outline (0.337.0; Alicja in the team's Figma,
/// 2026-12-29: "removed the white transparency and leave it just as black stroke", and Tengbo: "你就按照她做的最新版来吧");
/// in Bluemoon the light wash it has always had. The picked colour with no strength, so a tap fades in one tone.
Color _cnOff(_Ink ink) => isChina ? ink.btn.withValues(alpha: 0) : ink.card;

/// One choice: an outlined pill with a line icon on the left and a round check on the right; filled with ink when picked.
class _CnOpt extends StatelessWidget {
  final _Ink ink;
  final bool on, radio;
  final String label;
  final String? sub, icon;
  final VoidCallback onTap;
  const _CnOpt({super.key, required this.ink, required this.on, required this.label, required this.onTap, this.sub, this.icon, this.radio = false});
  @override
  Widget build(BuildContext context) {
    final fg = on ? ink.onBtn : ink.label;
    return Semantics(
      button: true,
      checked: on,
      inMutuallyExclusiveGroup: radio,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          constraints: BoxConstraints(minHeight: sub == null ? 48 : 64),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(color: on ? ink.btn : _cnOff(ink), borderRadius: BorderRadius.circular(999), border: Border.all(color: on ? ink.btn : ink.label, width: 1.25)),
          child: Row(children: [
            if (icon != null) ...[LineIcon(icon!, size: 20, stroke: 1.6, color: fg), const SizedBox(width: 12)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(label, style: TextStyle(fontSize: 16, fontWeight: on ? FontWeight.w600 : FontWeight.w500, height: 1.3, color: fg)),
                if (sub != null) Text(sub!, style: TextStyle(fontSize: 13, height: 1.35, color: fg.withValues(alpha: .72))),
              ]),
            ),
            const SizedBox(width: 12),
            _CnCk(on: on, ink: ink),
          ]),
        ),
      ),
    );
  }
}

/// The round check of a pill: an outline, or filled with a check (seal red in the season, the page's own colour otherwise).
class _CnCk extends StatelessWidget {
  final bool on;
  final _Ink ink;
  const _CnCk({required this.on, required this.ink});
  @override
  Widget build(BuildContext context) {
    final fill = ink.check ?? ink.onBtn, mark = ink.check != null ? _cnOnMark(ink) : ink.btn;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: on ? fill : const Color(0x00000000), border: Border.all(color: on ? fill : ink.label, width: 1.25)),
      child: AnimatedOpacity(opacity: on ? 1 : 0, duration: const Duration(milliseconds: 200), child: LineIcon(LineIcon.check, size: 13, stroke: 2.6, color: mark)),
    );
  }
}

/// The share of the font size to put in front of a centred line so that its ink is centred, not its box: the empty
/// right part of a full-width mark at the line's end, less the little space on the mark's left (PingFang SC and Noto
/// Sans SC keep these marks in the left of their square). 0 for a line that ends in a character or a digit.
double cnHang(String line) {
  if (line.isEmpty) return 0;
  switch (line[line.length - 1]) {
    case '？':
      return .44;
    case '！' || '）':
      return .5;
    case '。':
      return .58;
    case '，' || '、' || '；' || '：':
      return .6;
  }
  return 0;
}

/// One of a few side-by-side choices (女 / 男, 斤 / 公斤): an outlined pill, filled with ink when picked.
class _CnPill extends StatelessWidget {
  final String label;
  final bool on;
  final _Ink ink;
  final VoidCallback onTap;
  const _CnPill({super.key, required this.label, required this.on, required this.ink, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        inMutuallyExclusiveGroup: true,
        child: Pressable(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: on ? ink.btn : _cnOff(ink), borderRadius: BorderRadius.circular(999), border: Border.all(color: on ? ink.btn : ink.label, width: 1.25)),
            child: Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: on ? FontWeight.w600 : FontWeight.w500, height: 1.3, color: on ? ink.onBtn : ink.label)),
          ),
        ),
      );
}

/// One centred line that answers back (why, your sky), rising in when its words change; it keeps its place when empty.
class _CnSay extends StatelessWidget {
  final String text;
  final _Ink ink;
  final bool near; // the line names where you are: the location arrow leads it
  const _CnSay({super.key, required this.text, required this.ink, this.near = false});
  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final st = TextStyle(fontSize: 15, fontWeight: FontWeight.w500, height: 1.35, color: ink.label);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 24),
      child: AnimatedSwitcher(
        duration: Duration(milliseconds: still ? 0 : 400),
        switchInCurve: _spr,
        child: Semantics(
          key: ValueKey('$text-$near'),
          liveRegion: true,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (near && text.isNotEmpty) ...[LineIcon(Ph.navArrow, key: const ValueKey('obSkyNear'), size: 20, color: ink.label, fill: true), const SizedBox(width: 6)],
            Flexible(child: Text(text.isEmpty ? ' ' : text, textAlign: TextAlign.center, style: st)),
          ]),
        ),
      ),
    );
  }
}

/// What is drawn on the seal's red: white by day, the night's paper on the lighter red of the night (white is too pale there).
Color _cnOnMark(_Ink ink) => ink.darkBg ? ink.onBtn : const Color(0xFFFFFFFF);

extension _Cn on SetupState {
  /// The ink of 轻伴's steps: on the season's paper, or ([sky], and every day outside the season) on the evening sky.
  _Ink _cnInk(Palette pal, {bool sky = false}) {
    if (springOn && !sky) {
      final c = SpringColors.setup(pal.dark);
      // one ink for the titles, the bold words and the button, by day and at night (SpringColors, "Setup at night")
      final label = c.dark ? SpringColors.nightInk : const Color(0xFF2E2D2A);
      return _Ink(label, c.dark ? c.label2 : const Color(0xFF6D6658), c.dark ? const Color(0x80A69C8C) : const Color(0x806D6658), label, label, c.paper,
          const Color(0x00000000), c.tile, c.line, c.dark,
          check: c.cut);
    }
    return pal.dark
        ? const _Ink(Color(0xFFFFFFFF), Color(0xC7EBEBF5), Color(0x66EBEBF5), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0xFF000000), Color(0x1FFFFFFF), Color(0x24FFFFFF),
            Color(0x2EFFFFFF), true)
        : const _Ink(Color(0xFF1C1C1E), Color(0xC71C1C1E), Color(0x661C1C1E), Color(0xFF1C1C1E), Color(0xFF1C1C1E), Color(0xFFFFFFFF), Color(0x4DFFFFFF), Color(0x1F787880),
            Color(0x291C1C1E), false);
  }

  /// What 轻伴's steps are on: the paper (no corner 窗花), or the evening sky.
  Widget _cnBg(Palette pal) => springOn ? ColoredBox(color: SpringColors.setup(pal.dark).paper) : _grad(_cnDusk(pal.dark));

  /// the thin ticks ahead of the ruler's mark, and the mark itself
  Color _cnAhead(Palette pal) => springOn ? (pal.dark ? const Color(0x73EBEBF5) : const Color(0xFFB9A27A)) : (pal.dark ? const Color(0x80FFFFFF) : const Color(0x731C1C1E));
  Color _cnMark(_Ink ink) => ink.check ?? ink.label;

  /// a short phone (an iPhone SE or 8): the title is a little smaller and the lines closer, so a ruler page fits
  /// above the button without scrolling
  bool get _cnShort => MediaQuery.sizeOf(context).height < 700;

  /// Centred by what the eye sees. A full-width ？ or 。 takes a whole square but its ink sits in the left of it, so a
  /// centred line that ends in one reads as pushed to the left, and two lines of the same length read as flush left
  /// ("这个你确定是居中吗？你和开 并在一起了", Tengbo, 2026-12-20). Each line (broken by hand with \n) is centred by its
  /// ink: the empty part of its last mark is added in front of it ([cnHang]).
  Widget _cnMid(String text, TextStyle st, {Key? key, bool fit = false}) {
    final em = MediaQuery.textScalerOf(context).scale(st.fontSize!);
    final lines = text.split('\n');
    // [fit] (the title): a line never breaks inside itself; on a narrow phone or with large text it shrinks to stay whole
    Widget line(String t, Key? k) => Padding(
          padding: EdgeInsets.only(left: cnHang(t) * em),
          // a line that shrinks keeps its full height, so what is under a long title starts where it does under a short one
          child: fit ? SizedBox(height: em * (st.height ?? 1.2), child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, key: k, maxLines: 1, softWrap: false, style: st))) : Text(t, key: k, textAlign: TextAlign.center, style: st),
        );
    if (lines.length == 1) return line(text, key);
    return Column(key: key, mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final t in lines) line(t, null)]);
  }

  /// The title block: a large centred title (one line where the words allow, "这个应该写在一行里"; two at most, broken by
  /// hand) and one line under it. It keeps [minH] whatever its words, so what follows starts at the same height on
  /// the pages of a kind: 124 under a one-line title, 150 under the two lines of the weights. A second line under the
  /// title adds its own height ([cnLedeLine]), so the space between the words and what follows is the same as on the
  /// other pages (Tengbo, 2026-12-21, on the takeout page: "它的布局及其的紧凑 每段之间的间隙和其他的布局都不一样").
  Widget _cnHead(_Ink ink, String title, String lede, {double minH = 124}) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: (_cnShort ? math.min(minH, 132) : minH) + ('\n'.allMatches(lede).length) * cnLedeLine),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 10),
          Semantics(
            header: true,
            label: title.replaceAll('\n', ''),
            child: ExcludeSemantics(child: _cnMid(title, TextStyle(fontSize: _cnShort ? 30 : 34, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: 0, color: ink.label), fit: true)),
          ),
          if (lede.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: _cnMid(lede, TextStyle(fontSize: 15, height: 1.45, color: ink.label2))),
          const SizedBox(height: 16),
        ]),
      );

  /// the height of one line under a title: 15 pt at 1.45
  static const cnLedeLine = 15 * 1.45;

  /// the pages with a ruler, where a swipe back begins only at the left edge
  static const cnRuled = {'hours', 'start', 'weight', 'goal'};

  /// how far from the left edge a swipe back may begin on those pages (where the drag is told, a finger's slop after
  /// it touched)
  static const cnBackEdge = 44.0;

  /// The large number over a ruler, with its unit beside it. On a narrow phone with large text it shrinks to fit.
  Widget _cnRead(_Ink ink, Widget number, String unit) => Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: number)),
        if (unit.isNotEmpty) ...[const SizedBox(width: 6), Text(unit, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: ink.label))],
      ]);

  /// The birthday as a large reading: 1996 年 5 月 18 日, the numbers large and the units small, on one line that
  /// shrinks to fit a narrow phone.
  Widget _cnDate(_Ink ink, DateTime d, bool zh, {required bool set}) {
    final c = set ? ink.label : ink.label2;
    final big = _cnBig(ink, size: 56).copyWith(color: c), unit = TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: c);
    Widget n(String key, int v) => Text('$v', key: ValueKey(key), style: big);
    Widget u(String t) => Padding(padding: const EdgeInsets.only(left: 4, right: 8), child: Text(t, style: unit));
    return Semantics(
      label: DateWheel.label(d, zh),
      child: ExcludeSemantics(
        child: SizedBox(
          height: 80, // the same room as the weight's number, so the pages line up
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(key: const ValueKey('obBd'), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: zh
                  ? [
                      n('obBdY', d.year), u('年'), n('obBdM', d.month), u('月'), n('obBdD', d.day),
                      Padding(padding: const EdgeInsets.only(left: 4), child: Text('日', style: unit)),
                    ]
                  // English: 18 May 1996, the wheel's own order, the month in the small letters the units have in 中文
                  : [
                      n('obBdD', d.day),
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text(DateWheel.label(d, false).split(' ')[1], key: const ValueKey('obBdM'), style: unit.copyWith(fontSize: 28))),
                      n('obBdY', d.year),
                    ]),
            ),
          ),
        ),
      ),
    );
  }

  TextStyle _cnBig(_Ink ink, {double size = 76}) =>
      TextStyle(fontSize: size, fontWeight: FontWeight.w700, height: 1.05, letterSpacing: -size * .035, color: ink.label, fontFeatures: const [FontFeature.tabularFigures()]);

  Widget _cnChip(String t, _Ink ink, {Color? fill, Color? on, Key? key}) => Container(
        key: key,
        constraints: const BoxConstraints(minHeight: 28),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(999), border: Border.all(color: fill ?? ink.label, width: 1.25)),
        child: Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.3, color: fill == null ? ink.label : on, fontFeatures: const [FontFeature.tabularFigures()])),
      );

  /// One line under the number; it keeps room for three lines so the ruler below never moves.
  Widget _cnLine(String t, _Ink ink, {Key? key, bool strong = false}) => ConstrainedBox(
        constraints: BoxConstraints(minHeight: _cnShort ? 50 : 62),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: _cnMid(t, TextStyle(fontSize: 14, height: 1.45, color: strong ? ink.label : ink.label2), key: key),
        ),
      );

  String _two(int n) => n.toString().padLeft(2, '0');

  /// One of 轻伴's own steps.
  Widget _cnStep(int i) {
    final k = flow[i], pal = Palette.of(context), mq = MediaQuery.of(context);
    final ink = _cnInk(pal), bg = _cnBg(pal), id = _arrivalOf[k] ?? 0, zh = Lang.of(context);
    String l(String en, String z) => zh ? z : en;
    var body = <Widget>[];
    var cta = <Widget>[];
    var grow = false;
    Widget? note;
    Widget go({VoidCallback? onTap, Key? key}) => _Btn(l('Continue', '继续'), key: key, ink: ink, onTap: onTap);
    switch (k) {
      case 'welcome':
        return _cnWelcome(i, k, pal, mq, id);
      case 'why':
        final sp = springOn;
        // Bluemoon keeps its own drawings (Ph.cn) and "Ramadan" as the last answer, so the first ones read as an
        // everyday fasting app (Tengbo, 2026-11-29); 轻伴 has no Ramadan at all
        final w = sp
            ? [for (final x in _springWhy) (x.$1, _cnWhyIcon[x.$1]!, x.$4)]
            : [
                ('lose', Ph.cn(Ph.scale, _miScale), l('Lose weight', '减重')),
                ('snack', Ph.cn(Ph.cookie, _miFork), l('Stop eating late at night', '戒掉夜宵')),
                ('balance', Ph.cn(Ph.smiley, _miHeart), l('Feel better day to day', '每天感觉更好')),
                if (!isChina) ('ramadan', _miMoon, l('Ramadan', '斋月')),
              ];
        final say = {
              // while Ramadan mode is off for the launch (ramadanOn), the answer is still asked and kept, and promises nothing
              'ramadan': ramadanOn ? l('Ramadan mode will be ready, dawn to sunset.', '斋月模式会准备好，从黎明到日落。') : l('Thanks. Ramadan mode is still on its way.', '谢谢。斋月模式还在路上。'),
              'lose': l('Later, a few quick questions about where you start.', '稍后还有几个小问题，关于你的起点。'),
              'balance': l('A steady rhythm, one day at a time.', '一天一天，稳稳的节奏。'),
              'snack': l('Soon you pick when you stop eating.', '等下由你来定几点停止进食。'),
              'rhythm': '一天一天，稳稳的节奏。',
              'habit': '不着急，一次一小步。',
            }[ob.whyLast] ??
            '';
        body = [
          _cnHead(ink, l('What brings you here?', '你为什么想断食呢？'), l('Pick all that apply.', '可以多选，想到哪个选哪个。')),
          for (final x in w)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _CnOpt(
                key: ValueKey('why-${x.$1}'),
                ink: ink,
                on: ob.has(x.$1),
                icon: x.$2,
                label: x.$3,
                onTap: () {
                  Haptics.play('select');
                  refresh(() {
                    if (ob.why.remove(x.$1)) {
                      ob.whyLast = ob.why.isEmpty ? null : ob.why.last;
                    } else {
                      ob.why.add(x.$1);
                      ob.whyLast = x.$1;
                    }
                  });
                },
              ),
            ),
        ];
        note = _CnSay(key: const ValueKey('obWhySay'), text: say, ink: ink);
        cta = [go(onTap: ob.why.isEmpty ? null : next)];
      case 'before':
        body = [
          _cnHead(ink, l('Fasted before?', '以前断过食吗？'), l('It’s fine if not. We’ll go slowly.', '没断过也没关系，我陪你慢慢来。')),
          for (final o in [
            ('first', Ph.footprints, l('This is my first time', '这是第一次'), zh ? '那就从温和的 ${ratio(13, 11)} 开始' : 'Start with the gentle ${ratio(13, 11)}'),
            ('before', Ph.sealCheck, l('I’ve fasted before', '以前断过'), zh ? '那就从经典的 ${ratio(16, 8)} 开始' : 'Start with the classic ${ratio(16, 8)}'),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _CnOpt(
                key: ValueKey('fasted-${o.$1}'),
                ink: ink,
                on: ob.fasted == o.$1,
                radio: true,
                icon: o.$2,
                label: o.$3,
                sub: o.$4,
                onTap: () {
                  Haptics.play('select');
                  refresh(() => ob.fasted = o.$1);
                },
              ),
            ),
        ];
        cta = [go(onTap: next)];
      case 'hours':
        body = _cnHours(ink, pal, zh);
        cta = [go(onTap: next)];
      case 'start':
        body = _cnStart(ink, pal, zh);
        cta = [go(onTap: next)];
      case 'safety':
        // 性别 above the health answers (0.276.0, Tengbo picked "甲 放在健康那一步"): 男 drops 怀孕或哺乳期
        final opts = [
          if (ob.sex != 'm') ('preg', l('Pregnant or breastfeeding', '怀孕或哺乳期')),
          ('diab', l('I take medication for diabetes', '我在服用糖尿病药物')),
          ('ed', l('I have had an eating disorder', '我有过进食障碍')),
          ('none', l('None of these', '都不是')),
        ];
        Widget lab(String t, double top) => Padding(
              padding: EdgeInsets.only(top: top, bottom: 10),
              child: _cnMid(t, TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.3, color: ink.label2)),
            );
        body = [
          _cnHead(ink, l('A little about you', '再多了解你一点'), l('So Bluemoon fits you.', isChina ? '这样我才能照顾好你。' : '让轻伴更适合你。')),
          // 性别 is 轻伴's question alone (0.276.0)
          if (isChina) lab('性别（可不选）', 0),
          if (isChina) Row(children: [
            for (final o in const [('f', '女'), ('m', '男')]) ...[
              if (o.$1 != 'f') const SizedBox(width: 10),
              Expanded(
                child: _CnPill(
                  key: ValueKey('sex-${o.$1}'),
                  label: o.$2,
                  on: ob.sex == o.$1,
                  ink: ink,
                  onTap: () {
                    Haptics.play('select');
                    refresh(() {
                      // no third choice ("去掉不想说", Tengbo, 2026-12-20): not answering is leaving both empty, and a
                      // second tap on the picked one empties it again
                      ob.sex = ob.sex == o.$1 ? null : o.$1;
                      if (ob.sex == 'm') ob.safe.remove('preg');
                    });
                  },
                ),
              ),
            ],
          ]),
          lab(l('Is any of this true for you? Pick all that apply.', '下面有符合你的情况吗？可以多选。'), isChina ? 22 : 0),
          for (final o in opts)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _CnOpt(
                key: ValueKey('safe-${o.$1}'),
                ink: ink,
                on: ob.safe.contains(o.$1),
                label: o.$2,
                onTap: () => refresh(() {
                  final v = o.$1;
                  if (v == 'none') {
                    ob.safe = ob.safe.contains('none') ? [] : ['none'];
                  } else {
                    ob.safe.remove('none');
                    if (!ob.safe.remove(v)) ob.safe.add(v);
                  }
                }),
              ),
            ),
          if (ob.risky)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Text(l('Care mode keeps Bluemoon gentle: shorter fasts, no streaks, no long fasts. Please talk to your doctor first.', '关怀模式让轻伴更温和：断食更短，没有连续天数，也没有长时间断食。开始前请先咨询医生。'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.4, color: ink.label)),
            ),
        ];
        cta = [go(onTap: ob.safe.isEmpty ? null : next)];
      case 'takeout':
        // 要我帮你挡住外卖吗？ (0.281.0; Tengbo, 2026-12-21: "我在想要不要设置 让他们选择要不要打开就是外卖锁这个东西 在
        // onboarding里", picked "甲 单独问一页"). 先不用 is where it starts, so 继续 alone changes nothing. With 好, 继续
        // brings Apple's own two steps over this page (its permission, then its list of apps as a sheet: "可以直接在这个
        // 页面 弹窗一个几乎全屏的页面来进行后续的操作"), and then the next page whatever she did there: a no, or an empty
        // list, leaves the shield off and is not asked again.
        final sh = TakeoutShield.i;
        // what is true on the phone now (on, allowed and something picked), and what she wants: her tap, or else that
        final cur = sh.on && sh.auth == 'approved' && sh.count > 0, want = ob.takeout ?? cur;
        body = [
          _cnHead(ink, '要我帮你挡住外卖吗？', '断食一开始就挡住，到目标就放开。\n真有需要，每周我给你放开 $passWeekMin 分钟。'),
          for (final o in [(true, Ph.moped, '好，帮我挡住', '下一步选要挡的 App'), (false, Ph.handWaving, '先不用', '以后可以在「我的」里打开')])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _CnOpt(
                key: ValueKey(o.$1 ? 'takeout-yes' : 'takeout-no'),
                ink: ink,
                on: want == o.$1,
                radio: true,
                icon: o.$2,
                label: o.$3,
                sub: o.$4,
                onTap: () {
                  if (_toBusy) return;
                  Haptics.play('select');
                  refresh(() => ob.takeout = o.$1);
                },
              ),
            ),
        ];
        // Apple's permission can take seconds to come up (Tengbo, 2026-12-20: "it will wait like 10 seconds to show
        // up"), so the line says what is happening and the button waits
        note = ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 24),
          child: Center(
            child: Text(
              _toBusy ? '正在请求屏幕使用时间权限…' : '我看不到你选了哪些 App，也看不到你在里面做什么。',
              key: const ValueKey('obToNote'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, height: 1.4, color: _toBusy ? ink.label : ink.label2),
            ),
          ),
        );
        cta = [
          go(
            key: const ValueKey('obToNext'),
            onTap: _toBusy
                ? null
                : () async {
                    if (want == cur) return next();
                    refresh(() => _toBusy = true);
                    await sh.setOn(want);
                    if (!mounted) return;
                    // the rows now show what came of it: 先不用 again after a no or an empty list
                    refresh(() {
                      _toBusy = false;
                      ob.takeout = null;
                    });
                    next();
                  },
          ),
        ];
      case 'bday':
        // the birthday gives the age (and makes the day a free day each year). The wheel starts on a made-up date and
        // nothing is set until it has been turned, so 继续 waits for it.
        body = [
          _cnHead(ink, l('When’s your birthday?', '你的生日是哪天？'), l('Only for your age. Nobody else sees it.', '只用来算年龄，我不会告诉别人。')),
          // the date large in the middle like the hour, the time and the weight (Tengbo, 2026-12-21: "其他的数据 居中
          // 放大 保持一致性"): the numbers large, 年 月 日 small beside them as 斤 is; pale until the wheel has been turned
          _cnDate(ink, ob.bdDraft, zh, set: ob.bday != null),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              ob.bday == null
                  ? ConstrainedBox(constraints: const BoxConstraints(minHeight: 28), child: Center(child: Text(l('Turn the wheel', '转一转滚轮'), key: const ValueKey('obBdHint'), style: TextStyle(fontSize: 14, height: 1.45, color: ink.label2))))
                  : _cnChip(zh ? '${ob.ageNow} 岁' : 'Age ${ob.ageNow}', ink, key: const ValueKey('obAge')),
            ]),
          ),
          SizedBox(height: _cnShort ? 4 : 14),
          SizedBox(
            height: 180, // the wheel's own height: its band sits in the middle of it
            child: DateWheel(
              key: const ValueKey('obBdW'),
              value: ob.bdDraft,
              minYear: Now.dt().year - 100,
              maxYear: Now.dt().year - 13,
              zh: zh,
              band: ink.fill,
              ink: ink.label,
              onChanged: (d) => refresh(() {
                ob.bdDraft = d;
                ob.bday = d;
              }),
            ),
          ),
        ];
        cta = [go(key: const ValueKey('obBodyNext'), onTap: ob.bday == null ? null : next), _cnSkipBody(ink, zh)];
      case 'weight':
        body = _cnWeight(ink, pal, zh);
        cta = [go(key: const ValueKey('obWtNext'), onTap: next), _cnSkipBody(ink, zh)];
      case 'goal':
        body = _cnGoal(ink, pal, zh);
        cta = [
          go(key: const ValueKey('obGoalNext'), onTap: () {
            ob.bodyDone = true;
            next();
          }),
        ];
      case 'import':
        // Bluemoon alone: fasts from another app, the last question (0.312.0: the same page on the new frame)
        grow = true;
        body = _impBody(ink, zh, l, (t, d) => [_cnHead(ink, t, d)]);
        cta = ob.imp != null
            ? [go(key: const ValueKey('obImpNext'), onTap: next)]
            : [
                _Btn(l('Choose a file', '选择文件'), key: const ValueKey('obImpChoose'), ink: ink, onTap: () => pickAndRead(context, s, onSetup: _gotImport)),
                _Btn(l('Not now', '暂时不用'), key: const ValueKey('obImpSkip'), ink: ink, quiet: true, onTap: next),
              ];
        // where the file is, and that it is read on the phone: over the button like the line on the sky page, so the
        // button stays at the height it has on every page
        if (ob.imp == null) note = _impWhere(ink, l);
    }
    return _cnFrame(i, k, ink, bg, body, cta, id, mq, note: note, grow: grow);
  }

  /// 跳过 on the birthday and the weight: the whole starting point leaves the flow and keeps nothing; You're set
  /// takes its place as a new arrival.
  Widget _cnSkipBody(_Ink ink, bool zh) => _Btn(zh ? '跳过' : 'Skip', key: const ValueKey('obBodySkip'), ink: ink, quiet: true, onTap: () {
        refresh(() {
          ob.skip = true;
          ob.bodyDone = false;
          step = flow.indexOf('summary');
          _arrivalOf[flow[step]] = ++arrival;
          stagger = true;
        });
        _arrived();
      });

  // ---------- 多久: the arc of Today, the hours sliding under the mark as on 几点 ----------
  /// The hours someone may pick in setup: Custom's range, and the plans that are open (18 and 20 as 进阶 for someone new).
  List<int> cnHours() {
    final prof = Profile(fastedBefore: ob.before, safety: ob.risky);
    final out = <int>{for (var h = customMin; h <= ob.cMax(); h++) h};
    for (final id in const ['13', '16', '18', '20']) {
      if (const ['ok', 'soft'].contains(planStatus(id, prof, const []).st)) out.add(planById(id).fast);
    }
    return out.toList()..sort();
  }

  /// Picks [h] hours: one of the plans when there is one of that length and it is open, otherwise Custom.
  void cnPickHours(int h) {
    final prof = Profile(fastedBefore: ob.before, safety: ob.risky);
    final id = const {13: '13', 16: '16', 18: '18', 20: '20'}[h];
    final st = id == null ? '' : planStatus(id, prof, const []).st, was = ob.plan;
    refresh(() {
      if (st == 'ok' || st == 'soft') {
        ob.plan = id;
      } else {
        ob.plan = 'custom';
        ob.customH = h;
      }
      ob.planAuto = false;
    });
    if (st == 'soft' && was != id) Haptics.play('nope');
  }

  List<Widget> _cnHours(_Ink ink, Palette pal, bool zh) {
    String l(String en, String z) => zh ? z : en;
    final risky = ob.risky, before = ob.before, prof = Profile(fastedBefore: before, safety: risky);
    String stOf(String id) => planStatus(id, prof, const []).st;
    final sug = risky || !before ? '13' : '16';
    if (ob.plan == null || ob.planAuto || !const ['ok', 'soft'].contains(stOf(ob.plan!))) {
      ob.plan = sug; // the pre-selected plan follows the answers until the person picks one
      ob.planAuto = true;
    }
    final hours = cnHours(), p = planById(ob.plan!, ob.ch(s.customH));
    final h = hours.contains(p.fast) ? p.fast : hours.lastWhere((x) => x <= p.fast, orElse: () => hours.first);
    final soft = ob.plan != 'custom' && stOf(ob.plan!) == 'soft';
    final nick = {'13': l('The gentle one.', '最温和。'), '16': l('The classic.', '经典之选。'), '18': l('A longer stretch.', '更长的一段。'), '20': l('One main meal.', '一天一顿。')}[ob.plan] ?? l('Your own rhythm.', '你自己的节奏。');
    final Widget line = soft
        ? _cnLine(planStepNote(zh), ink, key: const ValueKey('obStepNote'), strong: true)
        : ob.plan == 'custom' && h < shortUnder && !risky
            ? _cnLine(shortLine[zh ? 1 : 0], ink, key: const ValueKey('obShort'))
            : risky
                ? _cnLine(l('Longer fasts stay off for you.', '长时间断食会一直对你关闭。'), ink, key: const ValueKey('obCareLine'))
                : springOn
                    ? _cnLine('过年吃得丰盛，先从 ${ratio(13, 11)} 或 ${ratio(16, 8)} 慢慢回到节奏。', ink, key: const ValueKey('obSpringPlan'))
                    : _cnLine(nick, ink, key: const ValueKey('obNick'));
    return [
      _cnHead(ink, l('How long each day?', '每天想断多久？'), l('Slide to pick. You can change it later.', '滑一滑尺子，选个舒服的。以后随时能改。')),
      _cnRead(ink, Text('$h', key: const ValueKey('obBigN'), style: _cnBig(ink)), l('hours', '小时')),
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _cnChip(ratio(h, 24 - h), ink, key: const ValueKey('obRatio')),
          if (ob.plan == sug) ...[const SizedBox(width: 8), _cnChip(l('Recommended', '推荐'), ink, key: const ValueKey('obTag'), fill: _cnMark(ink), on: ink.check != null ? _cnOnMark(ink) : ink.onBtn)],
          if (soft) ...[const SizedBox(width: 8), _cnChip(l('Advanced', '进阶'), ink, key: const ValueKey('obTag'), fill: ink.btn, on: ink.onBtn)],
        ]),
      ),
      line,
      _Bleed(Ruler(
        key: const ValueKey('obHours'),
        // the same arc and the same slide as 几点 (0.286.0; Tengbo, 2026-12-21: "那个选择 断食多少小时滑动那个弧尺的动画
        // 最好和几点不吃饭一样 保持一致性"): the mark stays at the top and the hours slide under it, an hour 9.6° apart as
        // there, a flick carries it on, and an hour that is not open has no number and is passed over
        shape: RulerShape.arcSlide,
        min: hours.first,
        max: hours.last,
        value: h,
        allowed: hours,
        sub: 4,
        gap: 9.6,
        label: (v) => hours.contains(v) ? '$v' : null,
        ink: ink.label,
        ahead: _cnAhead(pal),
        mark: _cnMark(ink),
        semanticLabel: l('Hours of fasting each day', '每天断食多久'),
        semanticValue: (v) => zh ? '$v 小时' : '$v hours',
        onChanged: cnPickHours,
      )),
    ];
  }

  // ---------- 几点: the same arc, the mark still and the day sliding under it ----------
  List<Widget> _cnStart(_Ink ink, Palette pal, bool zh) {
    String l(String en, String z) => zh ? z : en;
    final p = planById(ob.plan ?? '13', ob.ch(s.customH));
    final a = ob.start.split(':'), mins = int.parse(a[0]) * 60 + int.parse(a[1]), v = (mins / 15).round() % 96;
    final uh = mins / 60, eh = (uh + p.fast) % 24, next = uh + p.fast >= 24;
    final title = ob.has('snack') ? l('Stop eating when?', '晚上几点就不吃了？') : (ob.before ? l('Your usual start?', '平时几点开始断食？') : l('When will you start?', '打算几点开始断食？'));
    return [
      _cnHead(ink, title, l('When your last meal ends. Change it any time.', '也就是吃完最后一餐的时间。以后随时能改。')),
      _cnRead(ink, Text(ob.start, key: const ValueKey('obStart'), style: _cnBig(ink)), ''),
      Padding(
        padding: const EdgeInsets.only(top: 10),
        // the English line is the longest chip of setup: it shrinks to the page rather than run off a narrow phone with large text
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: _cnChip(zh ? '断食到${next ? '次日' : ''} ${clockH(eh)}' : 'Fast until ${clockH(eh)}${next ? ' tomorrow' : ''}', ink, key: const ValueKey('obUntil')))),
        ]),
      ),
      _cnLine(zh ? '进食 ${clockH(eh)} 至 ${clockH(uh)}。' : 'Eat ${clockH(eh)} to ${clockH(uh)}.', ink, key: const ValueKey('obWin')),
      _Bleed(Ruler(
        key: const ValueKey('obStartRuler'),
        shape: RulerShape.arcSlide,
        min: 0,
        max: 95,
        value: v,
        loop: true,
        major: 4,
        gap: 2.4, // a quarter of an hour; an hour is 9.6°
        label: (x) => x % 4 == 0 ? '${_two(x ~/ 4)}:00' : null,
        ink: ink.label,
        ahead: _cnAhead(pal),
        mark: _cnMark(ink),
        semanticLabel: l('When your fast starts', '开始断食的时间'),
        semanticValue: (x) => '${_two(x ~/ 4)}:${_two(x % 4 * 15)}',
        onChanged: (x) => refresh(() => ob.start = '${_two(x ~/ 4)}:${_two(x % 4 * 15)}'),
      )),
    ];
  }

  // ---------- 体重 and 目标 ----------
  /// 轻伴's weights slide on the same arc as the hours and the time (0.321.0; Tengbo, 2026-12-27: "在onboarding上 我觉得
  /// 所有需要用到尺子的都改成弧尺吧 就是体重那两个 都改掉"); Bluemoon's setup keeps the straight scale. A step is 1.6°, about
  /// as far apart as a point on the straight one, as on the scale of 日子.
  RulerShape get _cnWtShape => isChina ? RulerShape.arcSlide : RulerShape.flat;
  double get _cnWtGap => isChina ? 1.6 : 10;

  String _cnUnit(String u, bool zh) => u == 'kg' ? (zh ? '公斤' : 'kg') : (u == 'lb' ? (zh ? '磅' : 'lb') : '斤');

  ({int lo, int hi, int cur}) _cnWt(bool zh) {
    final units = weightUnits(zh);
    if (!units.contains(ob.unit)) ob.unit = units.first;
    final r = {'kg': (30, 250), 'lb': (70, 420), 'jin': (70, 420)}[ob.unit]!;
    return (lo: r.$1, hi: r.$2, cur: kgTo(ob.kg, ob.unit).round().clamp(r.$1, r.$2));
  }

  List<Widget> _cnWeight(_Ink ink, Palette pal, bool zh) {
    String l(String en, String z) => zh ? z : en;
    final w = _cnWt(zh), units = weightUnits(zh);
    return [
      _cnHead(ink, l('Mind sharing\nyour weight?', '方便问一下\n你的体重吗？'), l('Only you see it. It’s never shared.', '放心，我不会告诉别人，只有你知我知。'), minH: 150),
      _cnRead(ink, Text('${w.cur}', key: const ValueKey('obWt'), style: _cnBig(ink)), _cnUnit(ob.unit, zh)),
      const SizedBox(height: 26),
      _Bleed(Ruler(
        key: ValueKey('obWtRuler-${ob.unit}'),
        shape: _cnWtShape,
        min: w.lo,
        max: w.hi,
        value: w.cur,
        major: 5,
        gap: _cnWtGap,
        label: (v) => v % 10 == 0 ? '$v' : null,
        ink: ink.label,
        ahead: _cnAhead(pal),
        mark: _cnMark(ink),
        semanticLabel: l('Weight now', '现在的体重'),
        semanticValue: (v) => '$v ${_cnUnit(ob.unit, zh)}',
        onChanged: (v) => refresh(() {
          ob.kg = toKg(v.toDouble(), ob.unit);
          if (ob.goal != null && goalVal() == null) ob.goal = null; // the goal's choices follow today's weight
        }),
      )),
      const SizedBox(height: 18),
      Center(
        child: SizedBox(
          width: units.length > 2 ? 290 : 200,
          child: Row(key: const ValueKey('obUnit'), children: [
            for (final u in units) ...[
              if (u != units.first) const SizedBox(width: 10),
              Expanded(child: _CnPill(key: ValueKey('unit-$u'), label: _cnUnit(u, zh), on: ob.unit == u, ink: ink, onTap: () => refresh(() => ob.unit = u))),
            ],
          ]),
        ),
      ),
    ];
  }

  List<Widget> _cnGoal(_Ink ink, Palette pal, bool zh) {
    String l(String en, String z) => zh ? z : en;
    final w = _cnWt(zh), lo = (w.cur * .8).ceil(), gv = goalVal(), u = _cnUnit(ob.unit, zh), none = l('Not set', '不设');
    return [
      _cnHead(ink, l('A goal weight\nin mind?', '心里有个\n目标体重吗？'), l('It’s fine to leave it open.', '没有也没关系，可以先不设。'), minH: 150),
      // the words are smaller than a number; the line keeps the number's height so the ruler below never moves
      SizedBox(height: 80, child: Center(child: _cnRead(ink, Text(gv == null ? none : '$gv', key: const ValueKey('obGoal'), style: _cnBig(ink, size: gv == null ? 60 : 76)), gv == null ? '' : u))),
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [_cnChip('${l('Now', '现在')} ${w.cur} $u', ink, key: const ValueKey('obNow'))]),
      ),
      const SizedBox(height: 26),
      _Bleed(Ruler(
        key: ValueKey('obGoalRuler-${w.cur}-${ob.unit}'),
        shape: _cnWtShape,
        min: lo,
        max: w.cur,
        value: gv ?? w.cur,
        major: 5,
        gap: _cnWtGap,
        // the scale ends at today's weight, which means no goal
        label: (v) => v == w.cur ? none : (v % 5 == 0 && w.cur - v > (isChina ? 4 : (zh ? 2 : 5)) ? '$v' : null),
        ink: ink.label,
        ahead: _cnAhead(pal),
        mark: _cnMark(ink),
        semanticLabel: l('Goal weight', '目标体重'),
        semanticValue: (v) => v == w.cur ? none : '$v $u',
        onChanged: (v) => refresh(() => ob.goal = v >= w.cur ? null : toKg(v.toDouble(), ob.unit)),
      )),
    ];
  }

  // ---------- the first page ----------
  /// how large the 窗花 is on the first page: as wide as the page allows with the whole of it in view (Tengbo,
  /// 2026-12-20, picked "甲 月与梅再刻，整朵放大": cut by the top of the screen it lost half its moon), 168 on a
  /// 393 x 852 phone
  double cnCutRadius(Size z) => math.min(z.width * .4275, z.height * (z.height < 700 ? .17 : .2));

  Widget _cnWelcome(int i, String k, Palette pal, MediaQueryData mq, int id) {
    final zh = Lang.of(context);
    String l(String en, String z) => zh ? z : en;
    final ink = _cnInk(pal), cta = [
      _Btn(l('Get started', '开始'), ink: ink, onTap: next),
      // for people who already have an account: sign in and their backup brings them straight to Today
      if (!s.cloud.signedIn) _SignInLine(ink: ink, zh: zh, onTap: signIn),
    ];
    if (!springOn) {
      // 天色: the sky of the questions, the moon waiting to be lit (drag it)
      final bs = _bigSlot(mq.size.height);
      return _cnFrame(i, k, ink, _cnBg(pal), [
        const Spacer(flex: 2),
        _Slot(slotKey(k), bs),
        SizedBox(height: bs == 236 ? 18 : 10),
        Text(l('Bluemoon', '轻伴'), textAlign: TextAlign.center, style: TextStyle(fontSize: 48, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: zh ? 2 : -1.2, color: ink.label)),
        Padding(
          // every one of the 中文 lines ends in a 。: centred by its ink like the titles (cnHang)
          padding: EdgeInsets.only(top: 8, left: zh ? cnHang('。') * MediaQuery.textScalerOf(context).scale(17) : 0),
          child: _Swap(
            text: ob.filled ? l('A full moon is a finished fast.', '月亮圆了，就是一次断食完成。') : (reduce ? l('Fasting that follows the sky.', '跟着天空走的断食。') : l('Drag the moon.', '拖一拖月亮。')),
            style: TextStyle(fontSize: 17, height: 1.4, color: ink.label2),
            align: TextAlign.center,
          ),
        ),
        const Spacer(flex: 3),
        _InvitePill(store: s),
      ], cta, id, mq, grow: true);
    }
    // 整朵放大: 月与梅 whole and as wide as the page allows, under the status bar; the season's name below it
    final c = SpringColors.setup(pal.dark), d = 2 * cnCutRadius(mq.size) * 1.06;
    return _cnFrame(i, k, ink, _cnBg(pal), [
      SizedBox(height: math.max(mq.padding.top, 14) + 12),
      _Slot(slotKey(k), d),
      const SizedBox(height: 8),
      ExcludeSemantics(
        child: AnimatedOpacity(
          key: const ValueKey('obSpinHint'),
          opacity: spun || reduce ? 0 : .8,
          duration: const Duration(milliseconds: 500),
          child: Text('用手指转一转', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.4, letterSpacing: 1, color: c.red)),
        ),
      ),
      const Spacer(flex: 1),
      Text('轻伴', key: const ValueKey('obBrand'), textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: cnBrush, fontSize: 30, height: 1.3, letterSpacing: 4, color: c.red)),
      const SizedBox(height: 4),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('节后轻断季',
            key: const ValueKey('obSpringTitle'),
            textAlign: TextAlign.center,
            textScaler: TextScaler.noScaling,
            style: TextStyle(fontFamily: cnSong, fontWeight: FontWeight.w700, fontSize: 50, height: 1.2, letterSpacing: 6, color: c.red)),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(_springDates(), key: const ValueKey('obSpringDates'), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, letterSpacing: .5, color: ink.label2)),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 24),
        child: _cnMid('过年吃得丰盛，慢慢回到节奏。', TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.35, color: ink.label), key: const ValueKey('obSpringLine')),
      ),
      const Spacer(flex: 5),
      _InvitePill(store: s, paper: c),
    ], cta, id, mq, top: false, grow: true);
  }

  /// The frame of every 轻伴 step: the header, the body (24 pt from the sides unless a child is a [_Bleed]), one line
  /// that answers back ([note]) just over the button, the button, and the place under it.
  Widget _cnFrame(int i, String k, _Ink ink, Widget bg, List<Widget> body, List<Widget> cta, int id, MediaQueryData mq, {bool top = true, bool grow = false, Widget? note, Widget? over}) {
    final n = flow.length;
    var idx = 0;
    Widget inn(Widget w) => _In(key: ValueKey('$k-$id-${idx++}'), i: idx, play: stagger, child: w);
    Widget pad(Widget w) => Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: w);
    // the moon's place is measured where it rests, so it never moves with the entrance
    Widget wrap(Widget w) {
      if (w is _Slot) {
        idx++;
        return w;
      }
      if (w is Spacer || w is Expanded) return w;
      return inn(w is _Bleed ? w : pad(w));
    }

    final kids = [for (final w in body) wrap(w)];
    final say = note == null ? null : inn(pad(note));
    final foot = inn(pad(Column(key: const ValueKey('obCta'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      cta.first,
      const SizedBox(height: 4),
      // kept even when empty, so the button sits at the same height on every page
      ConstrainedBox(constraints: const BoxConstraints(minHeight: 44), child: cta.length > 1 ? cta[1] : const SizedBox.shrink()),
      for (var j = 2; j < cta.length; j++) cta[j],
    ])));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: ink.darkBg ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        // On a page with a ruler a slide to the right is nearly always meant for the ruler, and one that began a
        // little above or below it took the page back a step (Tengbo, 2026-12-21: "在摆弄那个弧尺的时候 很容易就swipe
        // right 到上一步"). There, back is a swipe from the left edge, as on iPhone, or the Back button.
        onHorizontalDragStart: i > 0 ? (d) => cnRuled.contains(k) && d.globalPosition.dx > cnBackEdge ? null : swipeStart(d) : null,
        onHorizontalDragUpdate: i > 0 ? swipeMove : null,
        onHorizontalDragEnd: i > 0 ? swipeEnd : null,
        child: Stack(children: [
          Positioned.fill(child: bg),
          Padding(
            padding: EdgeInsets.only(top: top ? math.max(mq.padding.top, 14) : 0, bottom: math.max(mq.padding.bottom, 12)),
            child: DefaultTextStyle(
              style: TextStyle(fontFamily: kFont, fontSize: 17, color: ink.label, letterSpacing: -.2),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (top) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _top(i, k, ink, n, Lang.of(context))),
                Expanded(
                  child: grow
                      // the spacers share the room; with big text on a small phone it scrolls instead of cutting off
                      ? LayoutBuilder(
                          builder: (context, box) => SingleChildScrollView(
                            key: ValueKey('scroll-$k'),
                            physics: const ClampingScrollPhysics(),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(minHeight: box.maxHeight),
                              child: IntrinsicHeight(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: kids)),
                            ),
                          ),
                        )
                      : SingleChildScrollView(
                          key: ValueKey('scroll-$k'),
                          physics: const BouncingScrollPhysics(),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: kids),
                        ),
                ),
                if (say != null) Padding(padding: const EdgeInsets.only(top: 8), child: say),
                Padding(padding: const EdgeInsets.only(top: 14), child: foot),
              ]),
            ),
          ),
          ?over,
        ]),
      ),
    );
  }
}

/// The compass of your sky, on 轻伴's location page (Tengbo, 2026-12-21: "那个日出日落的时间线 … 可以更加动态一点 比如这个
/// compass 但是日出和日落 应该是E and W"). A dial of ticks like the rulers', 东 南 西 北, and one needle that carries the sun
/// from the bearing where it really rises in that city to the bearing where it sets; the ticks it has passed turn to ink over
/// a soft wedge, and at sunset the sun turns into the moon. The noon sun is on top: south on top north of the equator, so the
/// east is on the left and the sun goes from left to right, as it does for someone who faces it; north on top south of it.
/// It is a picture of the day, not a compass: it never turns with the phone. [t] is the stage's clock in seconds (0 to 3.2).
class _CnCompass extends StatelessWidget {
  final double t, size;
  final _Ink ink;
  final ({double rise, double set})? az; // null in the polar night or day: the dial alone
  final bool southUp, zh;
  final String rise, set;
  final Color mark;
  const _CnCompass({super.key, required this.t, required this.ink, required this.size, required this.az, required this.southUp, required this.rise, required this.set, required this.mark, this.zh = true});

  static double ph(double t, double delay, double dur, [Curve c = Curves.linear]) => c.transform(((t - delay) / dur).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final r = size / 2 - 28, k = r / 132, c = size / 2;
    final endOp = .35 + .65 * ph(t, 2.15, .6, const Cubic(.16, 1, .3, 1));
    final num = TextStyle(fontSize: math.max(19, 24 * k), fontWeight: FontWeight.w700, height: 1.1, letterSpacing: -.4, color: ink.label, fontFeatures: const [FontFeature.tabularFigures()]);
    final lab = TextStyle(fontSize: math.max(11, 12 * k), fontWeight: FontWeight.w600, height: 1.3, color: ink.label2);
    Widget end(String key, String label, String time, double dx, double op) => Positioned(
          left: c + dx - 50,
          width: 100,
          top: c + 16 * k, // the half of the dial the needle never crosses
          child: Opacity(
            opacity: op,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: Column(mainAxisSize: MainAxisSize.min, children: [Text(label, style: lab), Text(time, key: ValueKey(key), style: num)]),
            ),
          ),
        );
    // the sun rises on the east side: on the left with the south on top, on the right with the north on top
    final dx = math.max(56 * k, 46.0) * (southUp ? -1 : 1);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(children: [
        Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _CompassPainter(t: t, ink: ink, az: az, southUp: southUp, mark: mark, r: r, zh: zh)))),
        end('skyRise', zh ? '日出' : 'Sunrise', rise, dx, 1),
        end('skySet', zh ? '日落' : 'Sunset', set, -dx, endOp),
      ]),
    );
  }
}

class _CompassPainter extends CustomPainter {
  final double t, r;
  final _Ink ink;
  final ({double rise, double set})? az;
  final bool southUp, zh;
  final Color mark;
  _CompassPainter({required this.t, required this.ink, required this.az, required this.southUp, required this.mark, required this.r, this.zh = true});

  /// Where the needle points, in degrees clockwise from north, [walk] of the way through the day: from the sunrise bearing
  /// through the noon side (the south with the south on top) to the sunset bearing.
  static double bearing(({double rise, double set}) az, bool southUp, double walk) =>
      southUp ? az.rise + (az.set - az.rise) * walk : az.rise - (az.rise + 360 - az.set) * walk;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), k = r / 132, rad = math.pi / 180;
    double th(double b) => (southUp ? b - 180 : b) * rad; // the angle on the page, clockwise from the top
    Offset at(double b, double d) => c + Offset(math.sin(th(b)), -math.cos(th(b))) * d;
    final arrive = _CnCompass.ph(t, 0, .35, Curves.easeOut), walk = _CnCompass.ph(t, .35, 2, const Cubic(.45, 0, .2, 1)), turn = _CnCompass.ph(t, 2.15, .5, Curves.ease);
    final a = az, s = ((t - 2.3) / .9).clamp(0.0, 1.0);
    final done = a == null ? 0.0 : bearing(a, southUp, walk);
    // the needle swings in from the north, walks the day, and settles with a small shake as a needle does
    final shake = s > 0 && s < 1 ? 5 * math.exp(-5 * s) * math.sin(s * 15) : 0.0;
    final point = a == null ? 0.0 : done + shake + (1 - arrive) * (southUp ? -60 : 60);
    bool passed(double d) {
      if (a == null || arrive < 1) return false;
      return southUp ? d >= a.rise - .01 && d <= done + .01 : (d <= a.rise + .01 && d >= done - .01) || (done < 0 && d >= done + 360 - .01);
    }

    // a soft wedge under the part of the day that has passed, as under the rulers
    if (a != null && arrive >= 1 && walk > 0) {
      final from = th(a.rise) - math.pi / 2, sweep = (done - a.rise) * rad, rr = r - 14 * k;
      canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy)
            ..arcTo(Rect.fromCircle(center: c, radius: rr), from, sweep, false)
            ..close(),
          Paint()..shader = RadialGradient(colors: [ink.label.withValues(alpha: 0), ink.label.withValues(alpha: ink.label.a * .10)]).createShader(Rect.fromCircle(center: c, radius: rr)));
    }
    // the ticks: every 5 degrees, longer every 15, longest at the four directions
    for (var d = 0; d < 360; d += 5) {
      final day = passed(d.toDouble()), card = d % 90 == 0, len = (card ? 12 : d % 15 == 0 ? 9 : 5) * k;
      canvas.drawLine(at(d.toDouble(), r), at(d.toDouble(), r - len), Paint()
        ..color = day ? ink.label : ink.label3
        ..strokeWidth = day ? 2.4 : (card ? 1.8 : 1.3)
        ..strokeCap = StrokeCap.round);
    }
    // the four directions; the east and the west a little stronger, they are what the page is about
    for (final (ch, en, d) in const [('北', 'N', 0.0), ('东', 'E', 90.0), ('南', 'S', 180.0), ('西', 'W', 270.0)]) {
      final strong = d == 90 || d == 270;
      final tp = TextPainter(
          text: TextSpan(text: zh ? ch : en, style: TextStyle(fontFamily: zh ? null : kFont, fontSize: (strong ? 19 : 16) * math.max(k, .85), fontWeight: FontWeight.w700, height: 1, color: strong ? ink.label : ink.label2)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, at(d, r - 30 * k) - Offset(tp.width / 2, tp.height / 2));
    }
    // the needle: its long side toward the sun, a short quiet tail
    final u = Offset(math.sin(th(point)), -math.cos(th(point))), n = Offset(-u.dy, u.dx) * (6.5 * k), tip = r - 48 * k;
    canvas.drawPath(Path()..addPolygon([c - u * (34 * k), c + n, c - n], true), Paint()..color = ink.label.withValues(alpha: ink.label.a * .22));
    canvas.drawPath(Path()..addPolygon([c + u * tip, c + n, c - n], true), Paint()..color = mark);
    canvas.drawCircle(c, 8.5 * k, Paint()..color = ink.onBtn);
    canvas.drawCircle(c, 8.5 * k, Paint()
      ..color = ink.label
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6);
    if (a == null) return;
    // the sun rides outside the ticks where the needle points, and turns into the moon at sunset (the arc's own sun and moon)
    final p = c + u * (r + 17), rs = 11.0, box = Rect.fromCircle(center: p, radius: rs);
    if (turn < 1) {
      canvas.drawCircle(p, rs, Paint()
        ..color = Color.fromRGBO(255, 190, 40, .45 * (1 - turn) * arrive)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
      canvas.drawCircle(
          p,
          rs,
          Paint()
            ..shader = const RadialGradient(center: Alignment(-.2, -.28), colors: [Color(0xFFFFF6C2), Color(0xFFFFD21F), Color(0xFFF5A800)], stops: [0, .5, 1]).createShader(box)
            ..color = Color.fromRGBO(0, 0, 0, (1 - turn) * arrive));
    }
    if (turn > 0) {
      canvas.saveLayer(box.inflate(24), Paint()..color = Color.fromRGBO(0, 0, 0, turn));
      canvas.drawCircle(p, rs + 2, Paint()
        ..color = const Color(0x73FFF8E1)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      canvas.drawCircle(p, rs, Paint()..shader = const RadialGradient(center: Alignment(-.24, -.32), colors: [Color(0xFFFFFFFF), Color(0xFFEEE8D9), Color(0xFFCFC7B2)], stops: [0, .55, 1]).createShader(box));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CompassPainter o) => o.t != t || o.ink != ink || o.az != az || o.southUp != southUp || o.mark != mark || o.r != r || o.zh != zh;
}
