part of 'setup.dart';

// ---------- colours of a step: the system's, the welcome's night, or the sky's (your sky, and You're set once the sky arrives) ----------
class _Ink {
  final Color label, label2, label3, link, btn, onBtn, card, fill, sep;
  final bool darkBg;

  /// Only on the paper of 轻伴's 节后轻断季: a hairline around the cards, and the red of a check that is on.
  final Color? hair, check;
  const _Ink(this.label, this.label2, this.label3, this.link, this.btn, this.onBtn, this.card, this.fill, this.sep, this.darkBg, {this.hair, this.check});

  /// 节后轻断季: ink on cream paper, seal-red buttons and checks, white cards with a pale red hairline.
  /// In dark mode (Tengbo's pick "乙 夜里的白窗花") the everyday black page and grey cards, cream links, the same red.
  factory _Ink.paper(SpringColors c) => _Ink(
      c.dark ? const Color(0xFFFFFFFF) : const Color(0xFF2E2D2A),
      c.dark ? const Color(0x99EBEBF5) : const Color(0xFF6D6658),
      c.dark ? const Color(0x4DEBEBF5) : const Color(0x806D6658),
      c.dark ? c.red : const Color(0xFF8F1F1B),
      c.cut,
      const Color(0xFFFFFFFF),
      c.card,
      c.tile,
      c.line,
      c.dark,
      hair: c.hair,
      check: c.cut);

  /// The same ink with another main button (the season's You're set at night: a white button on the night sky).
  _Ink withBtn(Color b, Color on) => _Ink(label, label2, label3, link, b, on, card, fill, sep, darkBg, hair: hair, check: check);

  /// The same ink with words that read on Today's real sky (You're set by day).
  _Ink on(SkyTheme look) => _Ink(label, SkyTheme.quiet(look.bands, dark: look.dark, to: 13), label3, darkBg ? link : label, btn, onBtn, card, fill, sep, darkBg, hair: hair, check: check);
  factory _Ink.plain(Palette p) => _Ink(p.label, p.label2, p.label3, p.link, p.tint, p.onTint, p.card, p.fill, p.separator, p.dark);
  factory _Ink.night(Palette p) => _Ink(const Color(0xFFFFFFFF), const Color(0xB8EBEBF5), const Color(0x66EBEBF5), const Color(0xFFFFCC00), p.tint, p.onTint,
      const Color(0x1AFFFFFF), const Color(0x24FFFFFF), const Color(0x29FFFFFF), true);
  factory _Ink.sky(Palette p) => p.dark
      ? const _Ink(Color(0xFFFFFFFF), Color(0xB8EBEBF5), Color(0x66EBEBF5), Color(0xFFFFD60A), Color(0xFFFFD60A), Color(0xFF000000), Color(0x1FFFFFFF),
          Color(0x24FFFFFF), Color(0x2EFFFFFF), true)
      : const _Ink(Color(0xFF1C1C1E), Color(0xB81C1C1E), Color(0x661C1C1E), Color(0xFF6B4F00), Color(0xFF1C1C1E), Color(0xFFFFFFFF), Color(0x8CFFFFFF),
          Color(0x1F787880), Color(0x291C1C1E), false);
}

/// The sky colours of the welcome and your sky (the web app's --sk-*), light and dark; You're set has Today's own by day.
List<Color> _skyGrad(String k, bool dark) => switch ((k, dark)) {
      ('day', false) => const [Color(0xFFA9D6F2), Color(0xFFE1F0FA)],
      ('sunset', false) => const [Color(0xFF9DB4D8), Color(0xFFF3B07C)],
      ('day', true) => const [Color(0xFF112F5A), Color(0xFF2B6AA6)],
      ('sunset', true) => const [Color(0xFF201C48), Color(0xFF5B3A6E), Color(0xFFA25A45)],
      _ => const [_navy, _navy],
    };

/// The evening sky the questions stand on. 轻伴's is a fifth nearer to white by day (0.337.0; Alicja in the team's Figma,
/// 2026-12-29: "I added 20% White on top"; Tengbo: "make it look more balanced"); a dark phone keeps its deep evening.
List<Color> _cnDusk(bool dark) => isChina && !dark ? const [Color(0xFFB1C3E0), Color(0xFFF5C096)] : _skyGrad('sunset', dark);

// its own layer, so fading one sky over another only blends two cached pictures
Widget _grad(List<Color> c) => RepaintBoundary(child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c, stops: c.length == 3 ? const [0, .55, 1] : null),
      ),
    ));

const _mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// The first days of Ramadan (js/core.js RAMADAN, the table the web app falls back on), until Ramadan mode is ported.
const _ramadan = [
  ['2025-03-01', 29], ['2026-02-18', 30], ['2027-02-08', 29], ['2028-01-28', 29], ['2029-01-16', 29], ['2030-01-05', 30], ['2030-12-26', 29], //
  ['2031-12-16', 29], ['2032-12-04', 30], ['2033-11-23', 30], ['2034-11-12', 30], ['2035-11-01', 30], ['2036-10-21', 29],
];

/// when Ramadan mode starts: "On now" during the season, otherwise the next first day, "From Feb 8"
String ramFromTxt(bool zh) {
  final today = dayKey(Now.ms());
  for (final r in _ramadan) {
    final st = r[0] as String, end = addDays(st, (r[1] as int) - 1);
    if (today.compareTo(st) >= 0 && today.compareTo(end) <= 0) return zh ? '进行中' : 'On now';
    if (st.compareTo(today) > 0) {
      final d = keyToDate(st);
      return zh ? '${d.month}月${d.day}日起' : 'From ${_mo[d.month - 1]} ${d.day}';
    }
  }
  return '';
}

/// The icons of the why step (the web app's MI).
const _miPeople = 'M9 11.5a3.4 3.4 0 1 0 0-6.8 3.4 3.4 0 0 0 0 6.8ZM2.8 19.5a6.2 6.2 0 0 1 12.4 0M15.6 4.8a3.2 3.2 0 0 1 0 6.2M17.5 13.7a6 6 0 0 1 3.7 5.3';
const _miMoon = 'M20 14.5A8 8 0 1 1 9.5 4a6.5 6.5 0 0 0 10.5 10.5Z';
const _miScale = 'M6 4h12a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2ZM8.5 11a3.5 3.5 0 0 1 7 0M12 11l1.6-2.2';
const _miFork = 'M7 3v6a2 2 0 0 0 4 0V3M9 9v12M16 21V3c-2 1-3 4-3 8h3';
const _miHeart = 'M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.5A4 4 0 0 1 19 10c0 5.6-7 10-7 10Z';

/// A coloured rounded square with a line icon (the web app's .mi).
Widget _mi(String d, String tone, bool dark) {
  final (bg, fg) = switch ((tone, dark)) {
    ('navy', false) => (_navy, const Color(0xFFF4EFE2)),
    ('navy', true) => (const Color(0xFF262B4D), const Color(0xFFF4EFE2)),
    ('green', false) => (const Color(0x2934C759), const Color(0xFF1E8E3E)),
    ('green', true) => (const Color(0x3330D158), const Color(0xFF30D158)),
    ('orange', false) => (const Color(0x29FF9500), const Color(0xFFB35C00)),
    ('orange', true) => (const Color(0x33FF9F0A), const Color(0xFFFFB340)),
    ('pink', false) => (const Color(0x21FF2D55), const Color(0xFFD70F45)),
    _ => (const Color(0x33FF375F), const Color(0xFFFF6482)),
  };
  return Container(
    width: 30,
    height: 30,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(9)),
    child: LineIcon(d, size: 18, stroke: 1.9, color: fg),
  );
}

extension _Steps on SetupState {
  /// One step, laid out like the web app's .ob-step: the header (Back, the moon's place, the language), the body, and the buttons at the foot.
  Widget stepView(int i) {
    final k = flow[i], pal = Palette.of(context), zh = Lang.of(context), mq = MediaQuery.of(context);
    // the pages of 0.278.0 (setup_cn.dart; 轻伴's, and Bluemoon's since 0.312.0); your sky and You're set below are
    // shared and wear their look
    if (newSetup && k != 'sky' && k != 'summary') return _cnStep(i);
    String l(String en, String z) => zh ? z : en;
    final sp = springOn ? SpringColors.setup(pal.dark) : null; // 节后轻断季: every step on paper (setup_spring.dart)
    var ink = sp != null ? _Ink.paper(sp) : _Ink.plain(pal);
    Widget bg = sp != null ? _paper(sp, mq) : ColoredBox(color: pal.bg);
    var body = <Widget>[];
    var cta = <Widget>[];
    var grow = false;
    final id = _arrivalOf[k] ?? 0;

    Widget h1(String t, {TextAlign align = TextAlign.left, EdgeInsets m = const EdgeInsets.only(top: 18, bottom: 8)}) => Padding(
          padding: m,
          child: Text(t, textAlign: align, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, height: 1.15, letterSpacing: zh ? 0 : -.6, color: ink.label)),
        );
    Widget lede(String t, {double mb = 18}) => Padding(
          padding: EdgeInsets.only(bottom: mb),
          child: Text(t, style: TextStyle(fontSize: 17, height: 1.4, color: ink.label2)),
        );

    switch (k) {
      case 'welcome':
        grow = true;
        if (sp == null) {
          ink = _Ink.night(pal);
          bg = Stack(fit: StackFit.expand, children: [const ColoredBox(color: _navy), _ObStars(on: true)]);
        } else {
          bg = _paper(sp, mq, corner: false);
        }
        final bs = _bigSlot(mq.size.height);
        body = sp != null ? _springWelcome(k, ink, sp, mq) : [
          const Spacer(flex: 3),
          _Slot(slotKey(k), bs),
          SizedBox(height: bs == 236 ? 20 : 14),
          const Spacer(flex: 10),
          Text(l('Bluemoon', '轻伴'), textAlign: TextAlign.center, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, height: 1.15, letterSpacing: zh ? 0 : -.7, color: ink.label)),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: _Swap(
              text: ob.filled ? l('A full moon is a finished fast.', '月亮圆了，就是一次断食完成。') : (reduce ? l('Fasting that follows the sky.', '跟着天空走的断食。') : l('Drag the moon.', '拖一拖月亮。')),
              style: TextStyle(fontSize: 17, height: 1.4, color: ink.label2),
              align: TextAlign.center,
            ),
          ),
          const Spacer(flex: 4),
          _InvitePill(store: s),
        ];
        cta = [
          _Btn(l('Get started', '开始'), ink: ink, onTap: next),
          // for people who already have an account: sign in and their backup brings them straight to Today
          if (!s.cloud.signedIn) _SignInLine(ink: ink, zh: zh, onTap: signIn),
        ];
      case 'why':
        // Ramadan comes last, so the first answers read as an everyday fasting app (Tengbo, 2026-11-29)
        // and the China edition has no Ramadan at all (Store.ramOn)
        final w = sp != null
            ? [for (final x in _springWhy) (x.$1, x.$2, '', x.$3, x.$4)]
            : [('lose', _miScale, 'green', 'Lose weight', '减重'), ('snack', _miFork, 'orange', 'Stop eating late at night', '戒掉夜宵'), ('balance', _miHeart, 'pink', 'Feel better day to day', '每天感觉更好'), if (!isChina) ('ramadan', _miMoon, 'navy', 'Ramadan', '斋月')];
        final say = {
              // while Ramadan mode is off for the launch (ramadanOn), the answer is still asked and kept, and promises nothing
              'ramadan': ramadanOn ? l('Ramadan mode will be ready, dawn to sunset.', '斋月模式会准备好，从黎明到日落。') : l('Thanks. Ramadan mode is still on its way.', '谢谢。斋月模式还在路上。'),
              'lose': l('Later, two quick questions about where you start.', '稍后还有两个小问题，关于你的起点。'),
              'balance': l('A steady rhythm, one day at a time.', '一天一天，稳稳的节奏。'),
              'snack': l('Soon you pick when you stop eating.', '等下由你来定几点停止进食。'),
              'rhythm': l('A steady rhythm, one day at a time.', '一天一天，稳稳的节奏。'),
              'habit': l('No hurry. One small step at a time.', '不着急，一次一小步。'),
            }[ob.whyLast] ??
            '';
        body = [
          h1(l('What brings you to fasting?', '是什么让你想断食？')),
          lede(l('Pick all that apply.', '可多选。')),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Column(children: [
              for (final x in w)
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: _Card(
                    key: ValueKey('why-${x.$1}'),
                    ink: ink,
                    on: ob.has(x.$1),
                    check: true,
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
                    child: Row(children: [
                      sp != null ? _miSpring(x.$2, sp) : _mi(x.$2, x.$3, pal.dark),
                      const SizedBox(width: 12),
                      Expanded(child: Text(zh ? x.$5 : x.$4, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.3, color: ink.label))),
                    ]),
                  ),
                ),
            ]),
          ),
          _Say(text: say, ink: ink, m: const EdgeInsets.fromLTRB(4, 7, 4, 0)),
        ];
        cta = [_Btn(l('Continue', '继续'), ink: ink, onTap: ob.why.isEmpty ? null : next)];
      case 'sky':
        return _skyStep(i, k, pal, zh, mq, id);
      case 'plan':
        body = _planBody(k, ink, zh, l, h1);
        cta = [_Btn(l('Continue', '继续'), ink: ink, onTap: next)];
      case 'safety':
        // 轻伴 asks 性别 here too, above the health answers (0.276.0, Tengbo picked "甲 放在健康那一步"): 男 drops 怀孕或哺乳期
        final askSex = isChina;
        final opts = [if (ob.sex != 'm') ('preg', 'Pregnant or breastfeeding', '怀孕或哺乳期'), ('diab', 'I take medication for diabetes', '我在服用糖尿病药物'), ('ed', 'I have had an eating disorder', '我有过进食障碍'), ('none', 'None of these', '都不是')];
        body = [
          if (!askSex) ...[
            h1(l('Is any of this true for you?', '下面有符合你情况的项目吗？')),
            lede(l('Pick all that apply.', '可多选。')),
          ] else ...[
            h1(l('A little about you', '先了解一下你')),
            lede(l('So Bluemoon fits you.', '让轻伴更适合你。'), mb: 6),
            _Label(l('Gender', '性别'), ink: ink, m: const EdgeInsets.fromLTRB(4, 8, 4, 8)),
            Row(children: [
              for (final o in const [('f', 'Female', '女'), ('m', 'Male', '男')]) ...[
                if (o.$1 != 'f') const SizedBox(width: 8),
                Expanded(
                  child: _Pill(
                    key: ValueKey('sex-${o.$1}'),
                    label: zh ? o.$3 : o.$2,
                    on: ob.sex == o.$1,
                    ink: ink,
                    onTap: () {
                      Haptics.play('select');
                      refresh(() {
                        ob.sex = o.$1;
                        if (o.$1 == 'm') ob.safe.remove('preg');
                      });
                    },
                  ),
                ),
              ],
            ]),
            _Label(l('Is any of this true for you? Pick all that apply.', '有符合你的情况吗？可多选。'), ink: ink, m: const EdgeInsets.fromLTRB(4, 20, 4, 0)),
          ],
          Padding(
            padding: EdgeInsets.only(top: askSex ? 8 : 12),
            child: Column(children: [
              for (final o in opts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _Card(
                    key: ValueKey('safe-${o.$1}'),
                    ink: ink,
                    on: ob.safe.contains(o.$1),
                    check: true,
                    round: true,
                    minH: 48,
                    pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    onTap: () => refresh(() {
                      final v = o.$1;
                      if (v == 'none') {
                        ob.safe = ob.safe.contains('none') ? [] : ['none'];
                      } else {
                        ob.safe.remove('none');
                        if (!ob.safe.remove(v)) ob.safe.add(v);
                      }
                    }),
                    child: Text(zh ? o.$3 : o.$2, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, height: 1.3, color: ink.label)),
                  ),
                ),
            ]),
          ),
          if (ob.risky)
            _Note(
              l('Care mode keeps Bluemoon gentle: shorter fasts, no streaks, no long fasts. Please talk to your doctor first.', '关怀模式让轻伴更温和：断食更短，没有连续天数，也没有长时间断食。开始前请先咨询医生。'),
              ink: ink,
            ),
        ];
        cta = [_Btn(l('Continue', '继续'), ink: ink, onTap: ob.safe.isEmpty ? null : next)];
      case 'body':
        body = _bodyBody(ink, zh, l, h1, lede);
        cta = [
          _Btn(l('Continue', '继续'), key: const ValueKey('obBodyNext'), ink: ink, onTap: ob.bday == null ? null : () {
            ob.bodyDone = true;
            next();
          }),
          _Btn(l('Skip', '跳过'), ink: ink, quiet: true, onTap: () {
            // the starting point leaves the flow; the step that took its place arrives as a new one
            refresh(() {
              ob.skip = true;
              ob.bodyDone = false;
              _arrivalOf[flow[step]] = ++arrival;
              stagger = true;
            });
            _arrived();
          }),
        ];
      case 'import':
        grow = true;
        body = _impBody(ink, zh, l, (t, d) => [h1(t), lede(d)]);
        final got = ob.imp != null;
        cta = got
            ? [_Btn(l('Continue', '继续'), key: const ValueKey('obImpNext'), ink: ink, onTap: next)]
            : [
                _Btn(l('Choose a file', '选择文件'), key: const ValueKey('obImpChoose'), ink: ink, onTap: () => pickAndRead(context, s, onSetup: _gotImport)),
                _Btn(l('Not now', '暂时不用'), key: const ValueKey('obImpSkip'), ink: ink, quiet: true, onTap: next),
                _impWhere(ink, l),
              ];
      case 'summary':
        return _summaryStep(i, k, pal, zh, mq, id);
    }
    return _frame(i, k, ink, bg, body, cta, grow, id, mq, zh);
  }

  /// A file came in on the import step: the step shows it (the number rolls up and the bars rise), then Continue.
  void _gotImport(ImpDone d) {
    refresh(() => ob.imp = d);
    Future.delayed(const Duration(milliseconds: 120), () {
      if (mounted && key == 'import') refresh(() => roll++);
    });
  }

  /// "Used another fasting app?": the hours a file brings, and twelve bars of when (the web app's obImpHtml).
  /// "Where do I find my file?" and that the file is read on the phone, under the import step's buttons.
  Widget _impWhere(_Ink ink, String Function(String, String) l) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
        child: Text.rich(
          TextSpan(
            style: TextStyle(fontSize: 13, height: 1.35, color: ink.label2),
            children: [
              TextSpan(
                text: l('Where do I find my file?', '去哪里找文件？'),
                // the new pages have no yellow: the link is the page's ink, bold
                style: newSetup ? TextStyle(color: ink.label, fontWeight: FontWeight.w600) : TextStyle(color: ink.link),
                recognizer: _whereTap ??= (TapGestureRecognizer()..onTap = () => whereSheet(context)),
              ),
              // on the new pages the two halves are two lines: as one, the last word stood alone on a second line
              TextSpan(text: '${newSetup ? '\n' : ' · '}${l('Read on this phone, never uploaded.', '只在这台手机上读取，不会上传。')}'),
            ],
          ),
          key: const ValueKey('obImpWhere'),
          textAlign: TextAlign.center,
        ),
      );

  /// [head] builds the title and the line under it in the page's own look.
  List<Widget> _impBody(_Ink ink, bool zh, String Function(String, String) l, List<Widget> Function(String title, String lede) head) {
    final d = ob.imp, got = d != null;
    final bars = impBars(s.fasts, zh);
    final mx = bars.fold<double>(1, (a, b) => math.max(a, b.h));
    final big = TextStyle(fontSize: 72, fontWeight: FontWeight.w700, height: 1.05, letterSpacing: -2.16, color: ink.label, fontFeatures: const [FontFeature.tabularFigures()]);
    return [
      // the new pages keep a title on one line (setup_cn.dart), so their English is shorter
      ...head(
        got ? l(newSetup ? 'Your fasts are here' : 'Your fasts came with you', '你的断食都带来了') : l(newSetup ? 'Used another app?' : 'Used another fasting app?', '用过别的断食应用？'),
        got
            ? (zh ? '${d.n} 次断食，最早到 ${monthYear(d.from, true)}。' : '${d.n >= 100 ? numTxt(d.n.toDouble()) : '${d.n}'} ${d.n == 1 ? 'fast' : 'fasts'}, back to ${monthYear(d.from, false)}.')
            : l(newSetup ? 'Bring your past fasts with you.' : 'Bring your past fasts, so Bluemoon starts where you are.', '把以前的断食带过来，轻伴从你现在的位置开始。'),
      ),
      const Spacer(),
      Column(key: const ValueKey('obImpHrs'), children: [
        // a long history (or big text) shrinks the number to fit, never cuts it off
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Roll(key: const ValueKey('obImpN'), text: got ? numTxt(d.hrs) : '0', play: roll, style: big),
            const SizedBox(width: 8),
            Text(l('hours', '小时'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: ink.label2)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Text(l('fasted before Bluemoon', '在轻伴之前已断食'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: ink.label2)),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: ExcludeSemantics(
            child: Column(children: [
              _ImpBars(key: ValueKey('obImpBars-$got'), h: [for (final b in bars) got && b.h > 0 ? math.max(.04, b.h / mx) : 0.0], fill: ink.fill, tint: newSetup ? ink.label : Palette.of(context).tint),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  height: 14,
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text(bars.first.l, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: ink.label2)),
                    Text(bars.last.l, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: ink.label2)),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ]),
      const Spacer(),
    ];
  }

  double _bigSlot(double h) => h < 600 ? 160 : (h < 720 ? 188 : 236);

  Widget _frame(int i, String k, _Ink ink, Widget bg, List<Widget> body, List<Widget> cta, bool grow, int id, MediaQueryData mq, bool zh, {Widget? over, Widget? note}) {
    if (newSetup) return _cnFrame(i, k, ink, bg, body, cta, id, mq, grow: grow, note: note, over: over);
    final n = flow.length;
    var idx = 0;
    // the moon's place is measured where it rests, so it never moves with the entrance
    Widget wrap(Widget w) {
      if (w is _Slot) {
        idx++;
        return w;
      }
      return w is Spacer || w is Expanded ? w : _In(key: ValueKey('$k-$id-${idx++}'), i: idx, play: stagger, child: w);
    }

    final kids = [for (final w in body) wrap(w)];
    final foot = wrap(Column(key: const ValueKey('obCta'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var j = 0; j < cta.length; j++) Padding(padding: EdgeInsets.only(top: j == 0 ? 0 : 10), child: cta[j]),
    ]));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: ink.darkBg ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: i > 0 ? swipeStart : null,
        onHorizontalDragUpdate: i > 0 ? swipeMove : null,
        onHorizontalDragEnd: i > 0 ? swipeEnd : null,
        child: Stack(children: [
          Positioned.fill(child: bg),
          Padding(
            padding: EdgeInsets.fromLTRB(16, math.max(mq.padding.top, 14), 16, 20 + mq.padding.bottom),
            child: DefaultTextStyle(
              style: TextStyle(fontFamily: kFont, fontSize: 17, color: ink.label, letterSpacing: -.2),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _top(i, k, ink, n, zh),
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
                Padding(padding: const EdgeInsets.only(top: 16), child: foot),
              ]),
            ),
          ),
          ?over,
        ]),
      ),
    );
  }

  /// Back on the left, the moon's place in the middle (it is the progress bar), the language on the welcome.
  Widget _top(int i, String k, _Ink ink, int n, bool zh) {
    if (springOn && k == 'welcome') return _springTop(sc);
    return SizedBox(
      height: 56,
      child: Row(children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: i > 0
                ? Semantics(
                    button: true,
                    label: zh ? '返回' : 'Back',
                    excludeSemantics: true,
                    child: GestureDetector(
                      key: const ValueKey('obBack'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => back(),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            SizedBox(
                              width: 10,
                              height: 18,
                              child: OverflowBox(alignment: Alignment.topLeft, maxWidth: 18, child: LineIcon('M8.5 1.5 1.5 9l7 7.5', size: 18, box: 18, stroke: 2, color: ink.link)),
                            ),
                            const SizedBox(width: 2),
                            Text(zh ? '返回' : 'Back', style: TextStyle(fontSize: 17, color: ink.link, letterSpacing: -.4)),
                          ]),
                        ),
                      ),
                    ),
                  )
                : null,
          ),
        ),
        SizedBox(width: 56, height: 56, child: i > 0 && i < n - 1 ? SizedBox(key: slotKey(k)) : null),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            // 轻伴 is 中文 only (Tengbo, 2026-12-06): no English switch on its welcome
            child: k == 'welcome' && !isChina
                ? GestureDetector(
                    key: const ValueKey('obLang'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => s.setLang(zh ? 'en' : 'zh'),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Center(widthFactor: 1, child: Text(zh ? 'English' : '中文', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: ink.label2))),
                      ),
                    ),
                  )
                : null,
          ),
        ),
      ]),
    );
  }

  // ---------- plan ----------
  List<Widget> _planBody(String k, _Ink ink, bool zh, String Function(String, String) l, Widget Function(String) h1) {
    final sp = springOn ? sc : null;
    final risky = ob.risky, before = ob.before, prof = Profile(fastedBefore: before, safety: risky);
    String stOf(String id) => planStatus(id, prof, const []).st;
    final sug = risky || !before ? '13' : '16';
    if (ob.plan == null || ob.planAuto || !['ok', 'soft'].contains(stOf(ob.plan!))) {
      ob.plan = sug; // the pre-selected plan follows the answers until the person picks one
      ob.planAuto = true;
    }
    final ids = before && !risky ? ['16', '13', '18', '20'] : ['13', '16', '18', '20'];
    final tiles = <Widget>[];
    for (final id in ids) {
      final st = stOf(id);
      if (st == 'hidden') continue;
      final p = planById(id), lk = st == 'locked', soft = st == 'soft';
      tiles.add(_Tile(
        key: ValueKey('plan-$id'),
        ink: ink,
        on: ob.plan == id,
        locked: lk,
        title: planLabel(p),
        sub: lk ? l('After 3 fasts', '完成 3 次后') : (soft ? l('Advanced', '进阶') : (id == sug ? l('Recommended', '推荐') : null)),
        bumpOnPick: soft,
        onTap: lk ? null : () => pickPlan(id, soft),
      ));
    }
    tiles.add(_Tile(key: const ValueKey('plan-custom'), ink: ink, on: ob.plan == 'custom', title: l('Custom', '自定义'), onTap: () => pickPlan('custom', false)));
    final rows = <Widget>[];
    for (var j = 0; j < tiles.length; j += 2) {
      rows.add(Padding(
        padding: EdgeInsets.only(top: j == 0 ? 0 : 8),
        child: j + 1 < tiles.length
            // one height for the pair, so a tile with a note (Recommended, Advanced) and one without line up
            ? IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: tiles[j]), const SizedBox(width: 8), Expanded(child: tiles[j + 1])]))
            : tiles[j],
      ));
    }
    final p = planById(ob.plan ?? '13', ob.ch(s.customH));
    final a = ob.start.split(':'), uh = int.parse(a[0]) + int.parse(a[1]) / 60, eh = (uh + p.fast) % 24;
    final nick = {'13': l('The gentle one.', '最温和。'), '16': l('The classic.', '经典之选。'), '18': l('A longer stretch.', '更长的一段。'), '20': l('One main meal.', '一天一顿。')}[ob.plan] ?? l('Your own rhythm.', '你自己的节奏。');
    final win = nick + (zh ? '进食 ${clockH(eh)} 至 ${clockH(uh)}。' : ' Eat ${clockH(eh)} to ${clockH(uh)}.');
    final startLbl = ob.has('snack') ? l('Stop eating at', '停止进食时间') : (before ? l('Usual start time', '通常开始时间') : l('When will you start?', '你打算几点开始？'));
    return [
      h1(l('Pick your plan', '选择你的计划')),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Seg(
        key: const ValueKey('obFasted'),
        // at night the everyday grey control ("乙": nothing warm on the black page)
        track: sp == null || sp.dark ? null : sp.tile,
        thumb: sp == null || sp.dark ? null : sp.card,
        labels: [l('New to fasting', '第一次断食'), l('I’ve fasted before', '以前断食过')],
        selected: before ? 1 : 0,
        onTap: (j) {
          Haptics.play('select');
          refresh(() => ob.fasted = j == 1 ? 'before' : 'first');
        },
      ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Roll(
            key: const ValueKey('obBigN'),
            text: '${p.fast}',
            play: roll,
            style: TextStyle(fontSize: 72, fontWeight: FontWeight.w700, height: 1.05, letterSpacing: -2.16, color: ink.label, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          const SizedBox(width: 8),
          Flexible(child: Text(l('hours fasting', '小时断食'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: ink.label2))),
        ]),
      ),
      _DayStrip(start: uh, fast: p.fast.toDouble(), ink: ink, tint: ink.check ?? Palette.of(context).tint, dark: Palette.of(context).dark || sp != null),
      _Say(key: const ValueKey('obWin'), text: win, ink: ink, m: const EdgeInsets.fromLTRB(4, 10, 4, 16)),
      if (sp != null) _springPlanLine(ink, sp),
      Column(key: const ValueKey('obTiles'), children: rows),
      if (ob.plan == 'custom')
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: _Group(ink: ink, children: [
            _pk(
              'obCustom',
              l('Fasting goal (hours)', '断食目标（小时）'),
              '${ob.ch(s.customH)}',
              ink,
              _SelWheel(
                labels: [for (var h = customMin; h <= ob.cMax(); h++) '$h'],
                index: ob.ch(s.customH) - customMin,
                unit: l('hours', '小时'),
                ink: ink,
                onChanged: (j) => refresh(() {
                  ob.customH = customMin + j;
                  ob.plan = 'custom';
                  ob.planAuto = false;
                }),
              ),
            ),
          ]),
        ),
      if (ob.plan == 'custom' && ob.ch(s.customH) < shortUnder && !risky)
        _Note(l(shortLine[0], shortLine[1]), key: const ValueKey('obShort'), ink: ink, size: 13),
      if (stOf(ob.plan!) == 'soft')
        _Note(planStepNote(zh), key: const ValueKey('obStepNote'), ink: ink, size: 14, color: ink.label),
      if (risky) _Note(l('Longer fasts stay off for you.', '长时间断食会一直对你关闭。'), ink: ink, size: 13),
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: _Group(ink: ink, children: [
          _pk('obStart', startLbl, ob.start, ink, _TimeWheel(value: ob.start, ink: ink, onChanged: (v) => refresh(() => ob.start = v))),
          if (ramadanOn && ob.has('ramadan') && !risky)
            _Row(label: l('Ramadan mode', '斋月模式'), value: ramFromTxt(zh), ink: ink),
        ]),
      ),
    ];
  }

  void pickPlan(String id, bool soft) {
    final was = ob.plan;
    refresh(() {
      ob.plan = id;
      ob.planAuto = false;
      roll++;
      if (id == 'custom' && was != 'custom') openPk = 'obCustom';
    });
    if (soft && was != id) Haptics.play('nope');
  }

  /// A row with a value in a grey pill; tapping it opens its wheel underneath (the web app's pkField). One wheel open at a time.
  Widget _pk(String id, String label, String value, _Ink ink, Widget wheel) {
    final open = openPk == id;
    return RevealOnOpen(
        open: open,
        child: Column(key: ValueKey(id), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Pressable(
        onTap: () => refresh(() => openPk = open ? null : id),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(children: [
              Expanded(child: Text(label, style: TextStyle(fontSize: 17, color: ink.label))),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: open ? (springOn ? sc.line : Palette.of(context).fill2) : ink.fill, borderRadius: BorderRadius.circular(8)),
                child: Text(value, style: TextStyle(fontSize: 17, color: ink.label, fontFeatures: const [FontFeature.tabularFigures()])),
              ),
            ]),
          ),
        ),
      ),
      AnimatedSize(
        duration: reduce ? const Duration(microseconds: 1) : const Duration(milliseconds: 400), // never zero: AnimatedSize would re-lay itself out mid-layout
        curve: const Cubic(.16, 1, .3, 1),
        alignment: Alignment.topCenter,
        child: open ? SizedBox(height: 180, child: wheel) : const SizedBox(width: double.infinity),
      ),
    ]));
  }

  // ---------- your starting point ----------
  List<Widget> _bodyBody(_Ink ink, bool zh, String Function(String, String) l, Widget Function(String) h1, Widget Function(String, {double mb}) lede) {
    String uLbl(String u) => u == 'kg' ? l('kg', '公斤') : (u == 'lb' ? l('lb', '磅') : '斤');
    final units = weightUnits(zh);
    if (!units.contains(ob.unit)) ob.unit = units.first == 'jin' ? 'jin' : 'kg';
    final r = {'kg': (30, 250), 'lb': (70, 420), 'jin': (70, 420)}[ob.unit]!;
    final cur = kgTo(ob.kg, ob.unit).round().clamp(r.$1, r.$2), lo = (cur * .8).ceil();
    final gv = goalVal();
    final goals = <int?>[null, for (var v = cur - 1; v >= lo; v--) v];
    return [
      h1(l('Your starting point', '你的起点')),
      lede(l('Only you see these. Your weight can be updated any time in Me.', '只有你能看到。体重随时可以在“我的”里更新。')),
      _Group(ink: ink, children: [
        // the birthday gives the age (and makes the day a free day each year); given once, here or later in Me
        _pk('obBd', l('Birthday', '生日'), ob.bday == null ? l('Add', '添加') : DateWheel.label(ob.bday!, zh), ink, DateWheel(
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
        )),
        _pk('obWt', l('Weight now', '现在的体重'), '$cur ${uLbl(ob.unit)}', ink, _SelWheel(
          labels: [for (var v = r.$1; v <= r.$2; v++) '$v ${uLbl(ob.unit)}'],
          index: cur - r.$1,
          ink: ink,
          onChanged: (j) => refresh(() {
            ob.kg = toKg((r.$1 + j).toDouble(), ob.unit);
            if (ob.goal != null && goalVal() == null) ob.goal = null; // the goal's choices follow today's weight
          }),
        )),
        _pk('obGoal', l('Goal weight', '目标体重'), gv == null ? l('Not set', '不设') : '$gv ${uLbl(ob.unit)}', ink, _SelWheel(
          key: ValueKey('goal-$cur-${ob.unit}'),
          labels: [for (final g in goals) g == null ? l('Not set', '不设') : '$g ${uLbl(ob.unit)}'],
          index: math.max(0, goals.indexOf(gv)),
          ink: ink,
          onChanged: (j) => refresh(() => ob.goal = goals[j] == null ? null : toKg(goals[j]!.toDouble(), ob.unit)),
        )),
      ]),
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Seg(
          key: const ValueKey('obUnit'),
          track: springOn && !sc.dark ? sc.tile : null,
          thumb: springOn && !sc.dark ? sc.card : null,
          labels: [for (final u in units) uLbl(u)],
          selected: units.indexOf(ob.unit),
          onTap: (j) => refresh(() => ob.unit = units[j]),
        ),
      ),
    ];
  }

  // ---------- your sky: why we ask for the location ----------
  Widget _skyStep(int i, String k, Palette pal, bool zh, MediaQueryData mq, int id) {
    String l(String en, String z) => zh ? z : en;
    final sp = springOn ? SpringColors.setup(pal.dark) : null; // 节后轻断季: the sun's walk is drawn on the paper
    final cn = newSetup; // the centred title, ink buttons, and the privacy line over the button (setup_cn.dart)
    final ink = cn ? _cnInk(pal) : (sp != null ? _Ink.paper(sp) : _Ink.sky(pal));
    final p = s.place, hereOk = p.key == 'here' && !hereStale(p), picked = p.key != 'here' && p.key != 'zone', set = hereOk || picked;
    final now = Now.ms(), pi = placeInfo(p, now), sun = sunTimes(pi, now), pol = sun.polar != null;
    // once the place is known the line is the city alone, as a weather app shows it (Tengbo, 2 Dec 2026); a shared
    // location takes the arrow that marks where you are. Only a spot with no listed city near keeps the old words.
    final city = hereOk ? hereCity(p, zh) : (picked ? placeName(p, zh) : null);
    final say = city ??
        (hereOk
            ? l('Matched to where you are.', '已对上你所在的地方。')
            : ob.geoBusy
                ? l('Finding your location…', '正在定位…')
                : ob.geoWhy == 'denied'
                    ? l('Location is off for Bluemoon. Pick your city instead.', '轻伴没有位置权限，请选择你的城市。')
                    : ob.geoWhy.isNotEmpty
                        ? l('Couldn’t find you. Pick your city instead.', '没能找到你的位置，请选择你的城市。')
                        : '');
    final W = (mq.size.width - 40).clamp(248.0, 342.0), hh = mq.size.height < 640 ? 100.0 : 132.0;
    final short = mq.size.height < 640;
    return _SkyStage(
      key: ValueKey('skystage-$id'),
      ok: set,
      dark: pal.dark,
      builder: (t) {
        double ph(double delay, double dur, [Curve c = Curves.linear]) => c.transform(((t - delay) / dur).clamp(0.0, 1.0));
        final endOp = .35 + .65 * ph(2.15, .6, const Cubic(.16, 1, .3, 1));
        final body = <Widget>[
          if (cn)
            _cnHead(
                ink,
                l('Bluemoon follows\nyour real sky', '我想跟着你的天空走'),
                ramadanOn && ob.has('ramadan')
                    ? l('Suhoor ends at your real dawn and iftar starts at your real sunset, to the minute. For that, we need your location.', '封斋在你那里真实的黎明结束，开斋在真实的日落开始，精确到分钟。所以我们需要你的位置。')
                    : l('A sun by day and a moon after dark, rising and setting with your own sunrise and sunset. For that, we need your location.', '白天的太阳、夜里的月亮，都跟着你那里\n真实的日出日落。所以想借用一下你的位置。'),
                minH: 0)
          else ...[
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 8),
            child: Text(l('Bluemoon moves with your real sky', '轻伴跟着你真实的天空走'),
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, height: 1.15, letterSpacing: zh ? 0 : -.6, color: ink.label)),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 0, bottom: 18),
            child: Text(
              ramadanOn && ob.has('ramadan')
                  ? l('Suhoor ends at your real dawn and iftar starts at your real sunset, to the minute. For that, we need your location.', '封斋在你那里真实的黎明结束，开斋在真实的日落开始，精确到分钟。所以我们需要你的位置。')
                  : l('Your timer is a sun by day and a moon after dark, rising and setting with your own sunrise and sunset. For that, we need your location.',
                      '计时器白天是太阳，天黑后是月亮，跟着你那里真实的日出日落升起和落下。所以需要你的位置。'),
              style: TextStyle(fontSize: 17, height: 1.4, color: ink.label2),
            ),
          ),
          ],
          const Spacer(flex: 6),
          if (cn)
            // 轻伴: the compass of your sky, the sun walking from where it rises in the east to where it sets in the west
            Center(
              child: _CnCompass(
                key: const ValueKey('skyHero'),
                t: t,
                ink: ink,
                size: math.min((mq.size.height * .375).clamp(220.0, 320.0), mq.size.width - 32),
                az: pol ? null : sunBearings(pi, now),
                southUp: pi.lat >= 0,
                rise: pol ? '–' : clockH(sun.rise),
                set: pol ? '–' : clockH(sun.set),
                mark: sp != null ? sp.cut : ink.label,
                zh: zh,
              ),
            )
          else ...[
          Center(child: SizedBox(key: const ValueKey('skyHero'), width: W, height: hh, child: RepaintBoundary(child: CustomPaint(painter: _ArcPainter(t: t, ink: ink))))),
          Padding(
            padding: short ? const EdgeInsets.fromLTRB(2, 10, 2, 4) : const EdgeInsets.fromLTRB(2, 16, 2, 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              _end(l('Sunrise', '日出'), pol ? '–' : clockH(sun.rise), ink, short, false),
              const SizedBox(width: 16),
              Expanded(
                child: Align(
                alignment: Alignment.bottomRight,
                child: Opacity(
                opacity: endOp,
                child: _end(l('Sunset', '日落'), pol ? '–' : clockH(sun.set), ink, short, true),
              ),
              ),
              ),
            ]),
          ),
          ],
          const Spacer(flex: 10),
          if (cn) _CnSay(key: const ValueKey('obSkySay'), text: say, ink: ink, near: hereOk && city != null) else _Say(key: const ValueKey('obSkySay'), text: say, ink: ink, m: EdgeInsets.zero, near: hereOk && city != null),
        ];
        final privacy = Text(l('Only your city is used, and it stays on this phone.', cn ? '我只记到城市，而且只留在这台手机上。' : '只用到城市，而且只留在这台手机上。'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.35, color: ink.label2));
        final cta = <Widget>[
          if (set || ob.geoBusy)
            _Btn(l('Continue', '继续'), ink: ink, onTap: next)
          else if (ob.geoWhy.isNotEmpty)
            _Btn(l('Pick your city', '选择你的城市'), ink: ink, onTap: pickCity)
          else
            _Btn(l('Use my location', '使用我的位置'), ink: ink, onTap: useLocation),
          if (!(set || ob.geoBusy)) _Btn(l('Not now', '暂时不用'), ink: ink, quiet: true, onTap: next),
          if (!cn) Padding(padding: EdgeInsets.fromLTRB(8, short ? 6 : 10, 8, 0), child: privacy),
        ];
        final bg = sp != null ? (cn ? _cnBg(pal) : _paper(sp, mq)) : Stack(fit: StackFit.expand, children: [
          _grad(_skyGrad('day', pal.dark)),
          Opacity(opacity: ph(.35, 1.9, const Cubic(.45, 0, .25, 1)), child: _grad(_cnDusk(pal.dark))),
          if (pal.dark)
            Positioned(left: 0, right: 0, top: 0, height: mq.size.height * .42, child: Opacity(opacity: ph(2.1, 1, Curves.ease), child: _ObStars(on: true))),
        ]);
        return _frame(i, k, ink, bg, body, cta, true, id, mq, zh, note: cn ? privacy : null);
      },
    );
  }

  Widget _end(String label, String time, _Ink ink, bool short, bool right) => Column(
        crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(label, textAlign: right ? TextAlign.right : TextAlign.left, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, height: 1.3, color: ink.label2)),
          Text(time,
              style: TextStyle(fontSize: short ? 28 : 34, fontWeight: FontWeight.w600, height: 1.1, letterSpacing: -.68, color: ink.label, fontFeatures: const [FontFeature.tabularFigures()])),
        ],
      );

  // ---------- You're set: one sentence, then the sky arrives ----------
  Widget _summaryStep(int i, String k, Palette pal, bool zh, MediaQueryData mq, int id) {
    String l(String en, String z) => zh ? z : en;
    final rk = ob.risky, ch = ob.ch(s.customH);
    final pid = rk && ob.plan != 'custom' ? '13' : (ob.plan ?? (ob.before ? '16' : '13'));
    final pl = planById(pid, ch);
    final a = ob.start.split(':'), uh = int.parse(a[0]) + int.parse(a[1]) / 60;
    final now = Now.ms(), pi = placeInfo(s.place, now), hp = placeHour(pi, now), sun = sunTimes(pi, now);
    final moon = moonAmt(uh, sun) >= .5;
    // 中文 has no spaces: the sentence comes in two halves that wrap as wholes, so a line never breaks inside 第一轮
    List<String> first;
    if (uh <= hp) {
      first = moon
          ? (zh ? ['你的第一轮月亮在等你，', '准备好就开始。'] : ['Your first moon is waiting. Start when you’re ready.'])
          : (zh ? ['你的第一个太阳在等你，', '准备好就开始。'] : ['Your first sun is waiting. Start when you’re ready.']);
    } else {
      final when = uh >= 17 ? l('Tonight at ', '今晚 ') : l('Today at ', '今天 ');
      final fill = moon ? '第一轮月亮开始亮起来。' : '第一个太阳开始亮起来。';
      if (ob.has('snack')) {
        first = zh ? ['$when${clockH(uh)} 停止进食，', fill] : ['$when${clockH(uh)}, you stop eating and your first ${moon ? 'moon' : 'sun'} starts to fill.'];
      } else {
        first = zh ? ['$when${clockH(uh)}，', fill] : ['$when${clockH(uh)}${moon ? ', your first moon starts to fill.' : ', your first sun starts to fill.'}'];
      }
    }
    final where = s.place.key == 'here' && hereCity(s.place, zh) == null
        ? l('sunrise and sunset where you are', '你所在地的日出日落')
        : (zh ? '${placeName(s.place, true)}的日出日落' : '${placeName(s.place, false)} sunrise and sunset');
    final firsts = '${planLabel(pl)} · ${uh <= hp ? (zh ? '通常 ${clockH(uh)} 开始 · ' : 'usual start ${clockH(uh)} · ') : ''}$where';
    // the ink follows the sky: by day the dawn colours as soon as it arrives, after dark white as the page darkens
    final day = skyOn && finSun, night = skyOn && !finSun;
    // 节后轻断季: the page is paper until the sky arrives, and the night's button is white (no yellow on this page)
    // 轻伴 (0.278.0): its own ink, and outside the season the page waits on the evening sky of the questions; no yellow
    final cn = newSetup;
    final sp = springOn ? SpringColors.setup(pal.dark) : null, rest = cn ? _cnInk(pal) : (sp != null ? _Ink.paper(sp) : _Ink.plain(pal));
    // 节后轻断季 (0.284.0): the page turns into Today's own paper for the hour (cream by day, the ink night after dark)
    // with Today's disc on it, never into the real sky: Today is on paper in the season, and paper, sky, paper was
    // too hard a cut (Tengbo, 2026-12-21: "这个背景的反差 差的有点太多了").
    final tp = sp != null ? SkyTheme.spring(finSky) : null;
    final tInk = tp == null ? null : _Ink(tp.ink, tp.ink2, tp.ink2.withValues(alpha: .5), tp.ink, tp.ink, tp.sky, const Color(0x00000000), tp.unlit, tp.rim, tp.dark);
    // Today's own sky for this minute (0.291.0), so Open Bluemoon hands the page over without a change of colour; after
    // sunset only once it is dark, for the page's words are white then
    final sky = tp == null && finSky.isNotEmpty ? SkyNow.look(s, finAt, dim: pal.dark) : null, look = finSun || (sky?.dark ?? false) ? sky : null;
    final skyInk = tInk ?? (look == null || !finSun ? rest : (cn ? _cnInk(pal, sky: true) : _Ink.sky(pal)).on(look));
    // 轻伴's night: the same white ink with a white Back (the yellow link is Bluemoon's)
    final nInk = tInk ?? (cn ? const _Ink(Color(0xFFFFFFFF), Color(0xB8EBEBF5), Color(0x66EBEBF5), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0xFF000000), Color(0x1AFFFFFF), Color(0x24FFFFFF), Color(0x29FFFFFF), true) : _Ink.night(pal));
    final ink = day ? skyInk : (night && nightInk ? nInk : rest);
    final btnInk = day ? skyInk : (night && nightInk && tInk != null ? tInk : ((sp != null || cn) && night && nightInk ? rest.withBtn(const Color(0xFFFFFFFF), const Color(0xFF000000)) : rest));
    // the moon rests exactly where Today's disc is (measured behind setup), so Open Bluemoon hands it over without a
    // jump; the body starts under the 56 pt header. Before Today has been measured, the usual big slot.
    final to = todayOrb, top = math.max(mq.padding.top, 14) + 56;
    final bs = to == null ? _bigSlot(mq.size.height) : to.width, drop = to == null ? 0.0 : math.max(0.0, to.top - top);
    final body = <Widget>[
      SizedBox(height: drop),
      _Slot(slotKey(k), bs),
      // Bluemoon (0.311.0): Today's disc is larger now, and so is the empty rim its box keeps round the moon (34 of
      // 236 points on each side). The sentence stays as far under the moon's edge as it stood under the smaller one
      SizedBox(height: bs >= 220 ? (cn ? 20 : math.max(0.0, 20 - math.max(0.0, bs - 236) * 34 / 236)) : 12),
      AnimatedDefaultTextStyle(
        duration: const Duration(milliseconds: 500),
        style: TextStyle(fontFamily: kFont, fontSize: 30, fontWeight: FontWeight.w700, height: 1.15, letterSpacing: zh ? 0 : -.6, color: ink.label),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 18, 8, 0),
          child: first.length == 1
              ? Text(first.single, key: const ValueKey('obFirst'), textAlign: TextAlign.center)
              : Wrap(key: const ValueKey('obFirst'), alignment: WrapAlignment.center, children: [
                  // 轻伴: a half stays on one line (it broke as 第一轮月亮开始亮起 / 来。 on a 393 pt phone) and shrinks a little to fit
                  for (final f in first) cn ? FittedBox(fit: BoxFit.scaleDown, child: Text(f, maxLines: 1, softWrap: false)) : Text(f, textAlign: TextAlign.center),
                ]),
        ),
      ),
      AnimatedDefaultTextStyle(
        duration: const Duration(milliseconds: 500),
        style: TextStyle(fontFamily: kFont, fontSize: 15, height: 1.4, color: ink.label2),
        child: Padding(padding: const EdgeInsets.fromLTRB(8, 12, 8, 0), child: Text(firsts, textAlign: TextAlign.center)),
      ),
      if (rk)
        AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 500),
          style: TextStyle(fontFamily: kFont, fontSize: 13, height: 1.35, color: ink.label2),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
            child: Text(zh ? '关怀模式已开启，从 ${planLabel(pl)} 开始。' : 'Care mode is on. You start at ${planLabel(pl)}.', textAlign: TextAlign.center),
          ),
        ),
      const Spacer(),
    ];
    final bg = Stack(fit: StackFit.expand, children: [
      if (cn && sp == null) _cnBg(pal) else ColoredBox(color: sp?.paper ?? pal.bg),
      AnimatedOpacity(
        opacity: skyOn ? 1 : 0,
        duration: reduce ? Duration.zero : Duration(milliseconds: sp != null ? 1100 : 2200),
        curve: Curves.ease,
        child: Stack(fit: StackFit.expand, children: [
          if (look != null)
            RepaintBoundary(child: DecoratedBox(key: const ValueKey('finSky'), decoration: BoxDecoration(gradient: look.gradient)))
          else
            _grad(tp != null ? [tp.sky, tp.sky2] : _skyGrad(finSky, pal.dark)),
          if (finSky == 'night') Opacity(opacity: tp?.stars ?? look?.stars ?? 1, child: const _ObStars(on: true)),
        ]),
      ),
    ]);
    return _frame(i, k, ink, bg, body, [
      _Btn(l('Open Bluemoon', '打开轻伴'), ink: btnInk, onTap: finish, key: const ValueKey('obDone')),
      // signed out, one quiet line offers the backup, in the text's ink (white once the night sky is in) (Tengbo, 2026-12-08: "we can also do A as well, just last one at
      // the onboarding"); never a step of its own, and Open Bluemoon stays the one button
      if (!s.cloud.signedIn) _SignInLine(ink: ink, zh: zh, save: true, onTap: () => signIn(save: true)),
    ], true, id, mq, zh);
  }
}

// ---------- pieces ----------

/// Where the big moon rests on the welcome and You're set (an empty box the moon layer is placed over).
/// Opened from a friend's invite link: the welcome says who invited you and to which group (the web app's .ob-inv). The
/// invite preview works without an account; until it answers, and without an invite, nothing shows.
class _InvitePill extends StatefulWidget {
  final Store store;

  /// 节后轻断季: the pill sits on paper instead of the night.
  final SpringColors? paper;
  const _InvitePill({required this.store, this.paper});
  @override
  State<_InvitePill> createState() => _InvitePillState();
}

class _InvitePillState extends State<_InvitePill> {
  Friends get f => widget.store.friends;

  @override
  void initState() {
    super.initState();
    f.addListener(_changed);
    if (f.joinCode.isNotEmpty && f.invited == null) f.lookUpInvite();
  }

  @override
  void dispose() {
    f.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final v = f.invited, zh = Lang.of(context), dark = Palette.of(context).dark, pc = widget.paper;
    if (v == null || (v['group_name'] as String? ?? '').isEmpty) return const SizedBox.shrink();
    final g = '“${v['group_name']}”', who = v['inviter_name'] as String? ?? '';
    final t = who.isNotEmpty ? (zh ? '$who 邀请你加入$g。' : '$who invited you to $g.') : (zh ? '你被邀请加入$g。' : 'You’re invited to $g.');
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Center(
        child: Semantics(
          liveRegion: true,
          child: Container(
            key: const ValueKey('obInv'),
            padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
            decoration: BoxDecoration(
              color: pc?.card ?? const Color(0x1FFFFFFF),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: pc?.hair ?? const Color(0x2EFFFFFF), width: .5),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: pc?.tile ?? (dark ? const Color(0x380A84FF) : const Color(0x21007AFF))),
                child: LineIcon(_miPeople, size: 17, stroke: 1.9, color: pc?.red ?? (dark ? const Color(0xFF5AB0FF) : const Color(0xFF0062CC))),
              ),
              const SizedBox(width: 10),
              Flexible(child: Text(t, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, height: 1.3, color: pc == null ? const Color(0xFFFFFFFF) : (pc.dark ? const Color(0xFFF3EBDD) : const Color(0xFF2E2D2A))))),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  final GlobalKey k;
  final double size;
  const _Slot(this.k, this.size);
  @override
  Widget build(BuildContext context) => Center(child: SizedBox(key: k, width: size, height: size));
}

/// Everything on a step arrives once: a short rise and fade, one after another (the web app's obin stagger).
class _In extends StatefulWidget {
  final int i;
  final bool play;
  final Widget child;
  const _In({super.key, required this.i, required this.play, required this.child});
  @override
  State<_In> createState() => _InState();
}

class _InState extends State<_In> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
  @override
  void initState() {
    super.initState();
    if (!widget.play) {
      c.value = 1;
    } else {
      Future.delayed(Duration(milliseconds: widget.i * 55 + 120), () {
        if (mounted) c.forward();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) c.value = 1;
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        builder: (context, child) {
          final v = _spr.transform(c.value);
          return Opacity(opacity: c.value.clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child));
        },
        // drawn once and then only moved and faded while it comes in
        child: RepaintBoundary(child: widget.child),
      );
}

/// One short line from the moon after an answer (the web app's .ob-say): a small moon and the words, rising in when they change.
class _Say extends StatefulWidget {
  final String text;
  final _Ink ink;
  final EdgeInsets m;
  final bool near; // the line names where you are: the location arrow stands in for the moon
  const _Say({super.key, required this.text, required this.ink, required this.m, this.near = false});
  @override
  State<_Say> createState() => _SayState();
}

class _SayState extends State<_Say> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 500), value: 1);
  @override
  void didUpdateWidget(_Say old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text && widget.text.isNotEmpty && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) c.forward(from: 0);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: widget.m,
        child: Visibility(
          visible: widget.text.isNotEmpty,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: AnimatedBuilder(
            animation: c,
            builder: (context, child) => Opacity(opacity: c.value, child: Transform.translate(offset: Offset(0, 6 * (1 - _spr.transform(c.value))), child: child)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 24),
              child: Row(children: [
                if (widget.near)
                  // the arrow's own left point sits on the 16 point margin, under the title (its path starts 3 of 24 in)
                  Transform.translate(offset: const Offset(-2.75, 0), child: LineIcon(LineIcon.near, key: const ValueKey('obSkyNear'), size: 22, color: widget.ink.label, fill: true))
                else
                  Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(center: Alignment(-.28, -.36), radius: .75, colors: [Color(0xFFFFFDF4), Color(0xFFE9E0C6), Color(0xFFBDB294)], stops: [0, .58, 1]),
                      boxShadow: [BoxShadow(color: Color(0x2E3C3214), blurRadius: 2, offset: Offset(0, 1))],
                    ),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(widget.text.isEmpty ? ' ' : widget.text, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, height: 1.35, color: widget.ink.label)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// A line that rises in when its words change (the welcome's line).
class _Swap extends StatelessWidget {
  final String text;
  final TextStyle style;
  final TextAlign align;
  const _Swap({required this.text, required this.style, required this.align});
  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        switchInCurve: _spr,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: AnimatedBuilder(animation: a, builder: (c, w) => Transform.translate(offset: Offset(0, 6 * (1 - a.value)), child: w), child: child),
        ),
        layoutBuilder: (cur, prev) => Stack(alignment: Alignment.center, children: [...prev.map((p) => Opacity(opacity: 0, child: p)), ?cur]),
        child: Text(text, key: ValueKey(text), textAlign: align, style: style),
      );
}

/// The big buttons at the foot: the main one, or a quiet text one under it.
/// "Already have an account? Sign in" under Get started on the welcome (0.145.0), and "Want a backup of your fasts?
/// Sign in" under Open Bluemoon on You're set (0.176.0, [save]).
class _SignInLine extends StatelessWidget {
  final _Ink ink;
  final bool zh, save;
  final VoidCallback onTap;
  const _SignInLine({required this.ink, required this.zh, required this.onTap, this.save = false});
  @override
  Widget build(BuildContext context) {
    final lead = save ? (zh ? '想给断食留个备份？' : 'Want a backup of your fasts? ') : (zh ? '已有账号？' : 'Already have an account? ');
    return Semantics(
        button: true,
        label: '$lead${zh ? '登录' : 'Sign in'}',
        excludeSemantics: true,
        child: Pressable(
          key: ValueKey(save ? 'obSaveLine' : 'obSignIn'),
          scale: 1,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: lead),
                  TextSpan(text: zh ? '登录' : 'Sign in', style: TextStyle(fontWeight: FontWeight.w600, color: ink.label)),
                ]),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, height: 1.3, color: ink.label2),
              ),
            ),
          ),
        ),
      );
  }
}

class _Btn extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final _Ink ink;
  final bool quiet;
  const _Btn(this.label, {super.key, required this.ink, this.onTap, this.quiet = false});
  @override
  Widget build(BuildContext context) {
    final off = onTap == null;
    final child = quiet
        ? ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(child: Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: newSetup ? ink.label : ink.label2))),
          )
        : newSetup
            // 轻伴 (0.278.0, Tengbo's sketch): one ink pill 240 wide in the middle of the page, not the full width
            ? Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  constraints: const BoxConstraints(minWidth: 240, minHeight: 54),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  decoration: BoxDecoration(color: ink.btn, borderRadius: BorderRadius.circular(999)),
                  child: Center(widthFactor: 1, heightFactor: 1, child: Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: ink.onBtn))),
                ),
              )
        : AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            constraints: const BoxConstraints(minHeight: 52),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: ink.btn, borderRadius: BorderRadius.circular(999)),
            child: Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: ink.onBtn, letterSpacing: -.4)),
          );
    return Semantics(
      button: true,
      enabled: !off,
      child: AnimatedOpacity(
        opacity: off ? .4 : 1,
        duration: const Duration(milliseconds: 250),
        child: Pressable(scale: quiet ? 1 : .97, onTap: onTap ?? () {}, child: child),
      ),
    );
  }
}

/// 节后轻断季: the pale red hairline around a card on paper (nothing in the everyday setup).
Decoration? _hair(_Ink ink) => ink.hair == null ? null : BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: ink.hair!, width: .5));

/// A white card you pick, with a round check on the right (why, the health check).
class _Card extends StatelessWidget {
  final _Ink ink;
  final bool on, check, round;
  final VoidCallback onTap;
  final Widget child;
  final double minH;
  final EdgeInsets pad;
  const _Card({super.key, required this.ink, required this.on, required this.onTap, required this.child, this.check = true, this.round = false, this.minH = 52, this.pad = const EdgeInsets.symmetric(horizontal: 16, vertical: 14)});
  @override
  Widget build(BuildContext context) => Semantics(
        checked: on,
        child: Pressable(
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: minH),
            padding: pad,
            decoration: BoxDecoration(color: ink.card, borderRadius: BorderRadius.circular(14)),
            foregroundDecoration: _hair(ink),
            child: Row(children: [Expanded(child: child), const SizedBox(width: 12), _Ck(on: on, ink: ink, heavy: round)]),
          ),
        ),
      );
}

/// A small grey heading over a row of choices (轻伴's 性别 and the health answers under it).
class _Label extends StatelessWidget {
  final String text;
  final _Ink ink;
  final EdgeInsets m;
  const _Label(this.text, {required this.ink, required this.m});
  @override
  Widget build(BuildContext context) => Padding(
        padding: m,
        child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.3, color: ink.label2)),
      );
}

/// One of a few side-by-side choices (轻伴's 女 / 男): the card, filled with the tint when picked.
class _Pill extends StatelessWidget {
  final String label;
  final bool on;
  final _Ink ink;
  final VoidCallback onTap;
  const _Pill({super.key, required this.label, required this.on, required this.ink, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), tint = ink.check ?? pal.tint, onTint = ink.check != null ? const Color(0xFFFFFFFF) : pal.onTint;
    return Semantics(
      button: true,
      selected: on,
      inMutuallyExclusiveGroup: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: on ? tint : ink.card, borderRadius: BorderRadius.circular(14)),
          foregroundDecoration: on ? null : _hair(ink),
          child: Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.3, color: on ? onTint : ink.label)),
        ),
      ),
    );
  }
}

/// The round check: an outlined circle, filled with the tint and a check when on.
class _Ck extends StatelessWidget {
  final bool on, heavy;
  final _Ink ink;
  final double opacity;
  const _Ck({required this.on, required this.ink, this.heavy = false, this.opacity = 1});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), tint = ink.check ?? pal.tint, onTint = ink.check != null ? const Color(0xFFFFFFFF) : pal.onTint;
    return Opacity(
      opacity: opacity,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: 22,
        height: 22,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: on ? tint : const Color(0x00000000), border: Border.all(color: on ? tint : ink.label2, width: 1.5)),
        child: AnimatedOpacity(
          opacity: on ? 1 : 0,
          duration: const Duration(milliseconds: 220),
          child: LineIcon(LineIcon.check, size: 14, stroke: heavy ? 3 : 2, color: onTint),
        ),
      ),
    );
  }
}

/// A plan tile (two to a row): the plan, an Advanced or "After 3 fasts" note, and the round check. A tap on an Advanced plan gives a small bump.
class _Tile extends StatefulWidget {
  final _Ink ink;
  final bool on, locked, bumpOnPick;
  final String title;
  final String? sub;
  final VoidCallback? onTap;
  const _Tile({super.key, required this.ink, required this.on, required this.title, this.sub, this.onTap, this.locked = false, this.bumpOnPick = false});
  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> with SingleTickerProviderStateMixin {
  late final AnimationController b = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
  @override
  void didUpdateWidget(_Tile old) {
    super.didUpdateWidget(old);
    if (widget.on && !old.on && widget.bumpOnPick && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) b.forward(from: 0);
  }

  @override
  void dispose() {
    b.dispose();
    super.dispose();
  }

  // the web app's bump: 1, 1.045, .975, 1.02, .995, 1
  static double _bump(double t) {
    const k = [[0.0, 1.0], [.18, 1.045], [.38, .975], [.58, 1.02], [.78, .995], [1.0, 1.0]];
    for (var i = 1; i < k.length; i++) {
      if (t <= k[i][0]) return k[i - 1][1] + (k[i][1] - k[i - 1][1]) * (t - k[i - 1][0]) / (k[i][0] - k[i - 1][0]);
    }
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget, ink = w.ink;
    return Semantics(
      selected: w.on,
      enabled: !w.locked,
      button: true,
      child: AnimatedBuilder(
        animation: b,
        builder: (context, child) => Transform.scale(scale: b.isAnimating ? _bump(const Cubic(.2, 1, .3, 1).transform(b.value)) : 1, child: child),
        child: Pressable(
          onTap: w.onTap ?? () {},
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            decoration: BoxDecoration(color: ink.card, borderRadius: BorderRadius.circular(14)),
            foregroundDecoration: _hair(ink),
            child: Row(children: [
              Expanded(
                child: Opacity(
                  opacity: w.locked ? .55 : 1,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(w.title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.25, color: ink.label, fontFeatures: const [FontFeature.tabularFigures()])),
                    if (w.sub != null) Text(w.sub!, style: TextStyle(fontSize: 13, height: 1.3, color: ink.label2)),
                  ]),
                ),
              ),
              const SizedBox(width: 12),
              _Ck(on: w.on, ink: ink, opacity: w.locked ? .35 : 1),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A rounded group of rows with hairlines between them.
class _Group extends StatelessWidget {
  final _Ink ink;
  final List<Widget> children;
  const _Group({required this.ink, required this.children});
  @override
  Widget build(BuildContext context) {
    final out = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) out.add(Padding(padding: const EdgeInsets.only(left: 16), child: Container(height: .5, color: ink.sep)));
      out.add(children[i]);
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: ink.card, borderRadius: BorderRadius.circular(14)),
      foregroundDecoration: _hair(ink),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: out),
    );
  }
}

class _Row extends StatelessWidget {
  final String label, value;
  final _Ink ink;
  const _Row({required this.label, required this.value, required this.ink});
  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(fontSize: 17, color: ink.label))),
            Text(value, style: TextStyle(fontSize: 17, color: ink.label2)),
          ]),
        ),
      );
}

class _Note extends StatelessWidget {
  final String text;
  final _Ink ink;
  final double size;
  final Color? color;
  const _Note(this.text, {super.key, required this.ink, this.size = 14, this.color});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
        child: Text(text, style: TextStyle(fontSize: size, height: 1.35, color: color ?? (size >= 14 ? ink.label : ink.label2))),
      );
}

/// A wheel of choices (the web app's pk-w), with an optional unit beside the band ("16  hours").
class _SelWheel extends StatelessWidget {
  final List<String> labels;
  final int index;
  final String? unit;
  final _Ink ink;
  final ValueChanged<int> onChanged;
  const _SelWheel({super.key, required this.labels, required this.index, required this.ink, required this.onChanged, this.unit});
  @override
  Widget build(BuildContext context) {
    final st = WheelBox.text(Palette.of(context)).copyWith(color: ink.label);
    return WheelBox(
      band: ink.fill,
      ink: ink.label,
      unit: unit,
      columns: [
        KeptPicker(
          key: const ValueKey('selWheel'),
          index: index,
          onSelectedItemChanged: (i) {
            Haptics.play('select');
            onChanged(i);
          },
          children: [for (final t in labels) unit == null ? Text(t, style: st) : WheelBox.unitRow(Text(t, style: st))],
        ),
      ],
    );
  }
}

/// Hours and minutes, 24-hour, each a looping wheel.
class _TimeWheel extends StatelessWidget {
  final String value;
  final _Ink ink;
  final ValueChanged<String> onChanged;
  const _TimeWheel({required this.value, required this.ink, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final a = value.split(':'), hh = int.parse(a[0]), mm = int.parse(a[1]);
    final st = WheelBox.text(Palette.of(context)).copyWith(color: ink.label);
    String two(int n) => n.toString().padLeft(2, '0');
    Widget col(int n, int sel, ValueChanged<int> on) => KeptPicker(
          key: ValueKey('timeWheel$n'),
          looping: true,
          index: sel,
          onSelectedItemChanged: (i) {
            Haptics.play('select');
            on(i % n);
          },
          children: [for (var i = 0; i < n; i++) Text(two(i), style: st)],
        );
    return WheelBox(band: ink.fill, columns: [
      col(24, hh, (h) => onChanged('${two(h)}:${two(int.parse(value.split(':')[1]))}')),
      col(60, mm, (m) => onChanged('${two(int.parse(value.split(':')[0]))}:${two(m)}')),
    ]);
  }
}

/// The 24-hour strip under the big number: the fasting hours lit in the tint, wrapping past midnight.
class _DayStrip extends StatelessWidget {
  final double start, fast;
  final _Ink ink;
  final Color tint;
  final bool dark;
  const _DayStrip({required this.start, required this.fast, required this.ink, required this.tint, required this.dark});
  @override
  Widget build(BuildContext context) {
    final wrap = start + fast > 24, eh = (start + fast) % 24;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final d = reduce ? Duration.zero : const Duration(milliseconds: 600);
    const c = Cubic(.16, 1, .3, 1);
    final edge = dark ? null : Border.all(color: const Color(0xFFC99F00), width: .5);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(builder: (context, b) {
          final w = b.maxWidth;
          return ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Container(
              key: const ValueKey('obDay'),
              height: 26,
              color: ink.fill,
              child: Stack(children: [
                AnimatedPositioned(duration: d, curve: c, left: w * start / 24, width: w * (wrap ? 24 - start : fast) / 24, top: 0, bottom: 0, child: Container(decoration: BoxDecoration(color: tint, border: edge))),
                AnimatedPositioned(duration: d, curve: c, left: 0, width: wrap ? w * eh / 24 : 0, top: 0, bottom: 0, child: Container(decoration: BoxDecoration(color: tint, border: edge))),
              ]),
            ),
          );
        }),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (final t in ['00:00', '06:00', '12:00', '18:00', '24:00'])
              Text(t, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: ink.label2, fontFeatures: const [FontFeature.tabularFigures()])),
          ]),
        ),
      ]),
    );
  }
}

/// The setup stars (the web app's obStars): twelve small stars over the night, twinkling.
class _ObStars extends StatefulWidget {
  final bool on;
  const _ObStars({required this.on});
  @override
  State<_ObStars> createState() => _ObStarsState();
}

class _ObStarsState extends State<_ObStars> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 12));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      c.stop();
    } else if (!c.isAnimating) {
      c.repeat();
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _StarsP(c), size: Size.infinite)));
}

class _StarsP extends CustomPainter {
  final Animation<double> a;
  _StarsP(this.a) : super(repaint: a);
  static const _s = [
    [10.0, 14, .5, .7], [26, 38, .35, .5], [84, 22, .55, .7], [92, 58, .35, .5], [14, 96, .4, .5], [70, 76, .4, .55], //
    [88, 132, .5, .6], [8, 150, .35, .5], [40, 170, .4, .5], [62, 12, .35, .5], [48, 186, .5, .6], [76, 168, .35, .45],
  ];
  @override
  void paint(Canvas canvas, Size size) {
    // viewBox 0 0 100 200, xMidYMid slice
    final k = math.max(size.width / 100, size.height / 200), ox = (size.width - 100 * k) / 2, oy = (size.height - 200 * k) / 2;
    final t = a.value * 12;
    for (var i = 0; i < _s.length; i++) {
      final st = _s[i];
      // twinkle: 3.2 s (every third 4 s), some started early, between a quarter and full
      final dur = i % 3 == 2 ? 4.0 : 3.2, delay = i % 3 == 2 ? -1.8 : (i % 2 == 1 ? -.9 : 0.0);
      final ph = ((t - delay) % dur) / dur, tw = .25 + .75 * (.5 - .5 * math.cos(ph * 2 * math.pi));
      canvas.drawCircle(Offset(ox + st[0] * k, oy + st[1] * k), st[2] * k, Paint()..color = Color.fromRGBO(255, 255, 255, st[3] * tw));
    }
  }

  @override
  bool shouldRepaint(_StarsP o) => false;
}

/// Your sky's own clock: plays the sun's walk once when the step arrives; rests at the end once a place is set.
class _SkyStage extends StatefulWidget {
  final bool ok, dark;
  final Widget Function(double t) builder;
  const _SkyStage({super.key, required this.ok, required this.dark, required this.builder});
  @override
  State<_SkyStage> createState() => _SkyStageState();
}

class _SkyStageState extends State<_SkyStage> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  bool _started = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.ok || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      c.value = 1;
    } else {
      c.forward();
    }
  }

  @override
  void didUpdateWidget(_SkyStage old) {
    super.didUpdateWidget(old);
    if (widget.ok && !old.ok) c.value = 1; // the location step rests at sunset once the location is in
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: c, builder: (context, _) => widget.builder(c.value * 3.2));
}

/// The arc of your sky: the horizon, the sun's path drawn as the sun walks from sunrise to sunset, where it turns into the moon.
class _ArcPainter extends CustomPainter {
  final double t;
  final _Ink ink;
  _ArcPainter({required this.t, required this.ink});

  double _ph(double delay, double dur, [Curve c = Curves.linear]) => c.transform(((t - delay) / dur).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, x0 = 14.0, x1 = w - 14, y0 = h - 30;
    final path = Path()
      ..moveTo(x0, y0)
      ..quadraticBezierTo(w / 2, 6, x1, y0);
    canvas.drawLine(Offset(0, y0), Offset(w, y0), Paint()
      ..color = ink.label3
      ..strokeWidth = 1);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, line..color = ink.label3);
    final m = path.computeMetrics().first, walk = _ph(.35, 2, const Cubic(.45, 0, .2, 1));
    if (walk > 0) canvas.drawPath(m.extractPath(0, m.length * walk), line..color = ink.label);
    final tk = _ph(2.2, .4, Curves.ease);
    if (tk > 0) {
      canvas.drawLine(Offset(x1, y0 - 14), Offset(x1, y0 + 10), Paint()
        ..color = ink.label2.withValues(alpha: ink.label2.a * tk)
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round);
    }
    final at = m.getTangentForOffset(m.length * walk)!.position;
    final turn = _ph(2.15, .5, Curves.ease);
    final r = Rect.fromCircle(center: at, radius: 15);
    if (turn < 1) {
      canvas.drawCircle(at, 15, Paint()
        ..color = Color.fromRGBO(255, 190, 40, .45 * (1 - turn))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
      canvas.drawCircle(
          at,
          15,
          Paint()
            ..shader = const RadialGradient(center: Alignment(-.2, -.28), colors: [Color(0xFFFFF6C2), Color(0xFFFFD21F), Color(0xFFF5A800)], stops: [0, .5, 1]).createShader(r)
            ..color = Color.fromRGBO(0, 0, 0, 1 - turn));
    }
    if (turn > 0) {
      canvas.saveLayer(r.inflate(30), Paint()..color = Color.fromRGBO(0, 0, 0, turn));
      canvas.drawCircle(at, 17, Paint()
        ..color = const Color(0x73FFF8E1)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
      canvas.drawCircle(at, 15, Paint()..shader = const RadialGradient(center: Alignment(-.24, -.32), colors: [Color(0xFFFFFFFF), Color(0xFFEEE8D9), Color(0xFFCFC7B2)], stops: [0, .55, 1]).createShader(r));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ArcPainter o) => o.t != t || o.ink != ink;
}

/// "Pick your city": type a few letters of a city or a country, in English or Chinese.
class _CitySheet extends StatefulWidget {
  final Store store;
  const _CitySheet({required this.store});
  @override
  State<_CitySheet> createState() => _CitySheetState();
}

class _CitySheetState extends State<_CitySheet> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context);
    String l(String en, String z) => zh ? z : en;
    final hits = searchCities(q, zh);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(l('Pick your city', '选择你的城市')),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: CupertinoSearchTextField(
          key: const ValueKey('cityQ'),
          autofocus: true,
          placeholder: l('City or country', '城市或国家'),
          onChanged: (v) => setState(() => q = v),
        ),
      ),
      if (q.trim().isEmpty)
        Note(l('For example Oslo, Chengdu or Mecca.', '例如 奥斯陆、成都 或 麦加。'), size: 13)
      else if (hits.isEmpty)
        Note(l('No city by that name. Try a bigger city nearby.', '没有找到这个城市，试试附近的大城市。'), size: 13)
      else
        Group(children: [
          for (final h in hits)
            Pressable(
              key: ValueKey('city-${h.id}'),
              onTap: () {
                Haptics.play('select');
                widget.store.setPlace(h.place);
                Navigator.of(context).pop();
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(h.name, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: pal.label)),
                    if (h.sub.isNotEmpty) Text(h.sub, style: TextStyle(fontSize: 13, color: pal.label2)),
                  ]),
                ),
              ),
            ),
        ]),
      Btn(l('Cancel', '取消'), sec: true, onTap: () => Navigator.of(context).pop()),
    ]);
  }
}

/// The import step's bars (the web app's obImpBars): twelve parts of the history, each with the hours fasted in it (one bar
/// per fast for 12 or fewer), so the row is full however long or short the history is. The first and last are labelled.
List<({double h, String l})> impBars(List<Fast> fasts, bool zh) {
  final done = [for (final f in fasts) if (f.end != null) f]..sort((a, b) => a.end!.compareTo(b.end!));
  const n = 12;
  if (done.isEmpty) return List.filled(n, (h: 0.0, l: ''));
  const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  String ml(int t) {
    final d = DateTime.fromMillisecondsSinceEpoch(t), y = '${d.year}'.substring(2);
    return zh ? '$y年${d.month}月' : '${mo[d.month - 1]} \u2019$y'; // "Jul '25", never "Jul 25", which reads as a day
  }

  double hrs(Fast f) => (f.end! - f.start) / H;
  if (done.length <= n) return [for (var j = 0; j < done.length; j++) (h: hrs(done[j]), l: j == 0 || j == done.length - 1 ? ml(done[j].end!) : '')];
  final t0 = done.first.start, t1 = done.last.end!, w = (t1 - t0) / n;
  final h = List.filled(n, 0.0);
  for (final f in done) {
    h[((f.end! - t0) / w).floor().clamp(0, n - 1)] += hrs(f);
  }
  return [for (var i = 0; i < n; i++) (h: h[i], l: i == 0 ? ml(t0) : (i == n - 1 ? ml(t1) : ''))];
}

/// Grey tracks with the gold rising in them, one after another (45 ms apart, the web app's spring), when a file came in.
class _ImpBars extends StatefulWidget {
  final List<double> h;
  final Color fill, tint;
  const _ImpBars({super.key, required this.h, required this.fill, required this.tint});
  @override
  State<_ImpBars> createState() => _ImpBarsState();
}

class _ImpBarsState extends State<_ImpBars> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: Duration(milliseconds: 700 + 45 * (widget.h.length - 1)));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (c.status == AnimationStatus.dismissed) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        c.value = 1;
      } else {
        c.forward();
      }
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.h.length, total = c.duration!.inMilliseconds;
    return SizedBox(
      height: 120,
      child: AnimatedBuilder(
        animation: c,
        builder: (context, _) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < n; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 18),
                  child: Container(
                    key: ValueKey('impBar$i'),
                    height: 120,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(color: widget.fill, borderRadius: BorderRadius.circular(6)),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: (widget.h[i] * _spr.transform(((c.value * total - i * 45) / 700).clamp(0.0, 1.0))).clamp(0.0, 1.0),
                        widthFactor: 1,
                        child: DecoratedBox(decoration: BoxDecoration(color: widget.tint, borderRadius: BorderRadius.circular(6))),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}
