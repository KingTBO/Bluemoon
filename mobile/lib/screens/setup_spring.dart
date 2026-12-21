part of 'setup.dart';

// 轻伴's 「节后轻断季」 in setup (Tengbo, 2026-12-10; pictures and the prototype he approved:
// /mnt/project-files/fasting-app/china/spring-season/, jiehou-qingqi-final-v5.png screens 1 to 4). Setup is on cream
// paper in the tone of a 窗花, with red buttons and checks; the opening page shows the name in brush writing, the
// 窗花 "月与梅" and the season's title; the 窗花 plays the part of setup's moon (see SetupState, "节后轻断季").
// Only while the season's look is on (Store.springLook), only in 轻伴. The state and its easing are in setup.dart.

const _miClock = 'M12 20.5a8.5 8.5 0 1 0 0-17 8.5 8.5 0 0 0 0 17ZM12 7.2v5l3.3 2.1';
const _miSprout = 'M12 20.4V11.3M12 11.5C12 7.7 9.1 5.5 5 5.5c0 3.8 2.6 6 7 6ZM12 14.4c0-3.1 2.4-5 6.5-5 0 3.4-2.4 5.3-6.5 5Z';

/// "Why" in the season: what people want after the holiday (Tengbo's four, 2026-12-10). `lose` and `snack` are the
/// everyday answers under the season's words; `rhythm` and `habit` are new and ask nothing more of the app.
const _springWhy = [
  ('lose', _miScale, 'Lose weight after the New Year', '年后减重'),
  ('rhythm', _miClock, 'Get my daily rhythm back', '把作息调回来'),
  ('snack', _miFork, 'Stop late-night food and snacks', '戒掉夜宵和零食'),
  ('habit', _miSprout, 'A good habit for the new year', '新的一年，养个好习惯'),
];

/// A red line icon on a pale red tile (the season's form of [_mi]).
Widget _miSpring(String d, SpringColors c) => Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(9)),
      child: LineIcon(d, size: 18, stroke: 1.9, color: c.red),
    );

/// The paper every step of the season's setup is on; the steps after the opening page carry a 角花 that the
/// screen's top right corner cuts.
Widget _paper(SpringColors c, MediaQueryData mq, {bool corner = true}) => Stack(fit: StackFit.expand, children: [
      ColoredBox(color: c.paper),
      if (corner) Positioned(right: -58, top: math.max(mq.padding.top, 14) + 28 - 53, child: PaperCut(CutArt.corner, key: const ValueKey('obCorner'), color: c.window, size: 106)),
    ]);

/// 回纹: the small meander line under the season's title.
class _Meander extends CustomPainter {
  final Color color;
  const _Meander(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    const u = 5.0;
    final p = Path();
    for (var x = 0.0; x < size.width; x += u * 3) {
      p
        ..moveTo(x, u * 2)
        ..relativeLineTo(0, -u * 2)
        ..relativeLineTo(u * 2, 0)
        ..relativeLineTo(0, u * 1.3)
        ..relativeLineTo(-u, 0)
        ..relativeLineTo(0, -u * .6);
    }
    canvas.drawPath(
      p,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_Meander o) => o.color != color;
}

/// The 窗花 as setup's moon: the ring (turning), the middle of 月与梅 or the paper moon it folds into.
class _SpringHero extends CustomPainter {
  final Rect hero, ringAt;
  final double ang, inner, wax, ringA, paperA, grow;
  final Color color;
  const _SpringHero({required this.hero, required this.ringAt, required this.ang, required this.inner, required this.wax, required this.ringA, required this.paperA, required this.grow, required this.color});

  /// the 窗花's radius in a box [w] wide: the whole box on the opening page, a little inside it in the header
  static double radius(double w, double inner) => w / 2 / 1.06 * (.86 + .14 * inner);

  @override
  void paint(Canvas canvas, Size size) {
    final r = radius(hero.width, inner);
    CutArt.ring.paint(canvas, ringAt.center, radius(ringAt.width, inner), color, turns: ang / 360, opacity: ringA);
    if (inner > .01) CutArt.moonPlum.paint(canvas, hero.center, r, color, opacity: inner * paperA);
    // on the last step the paper disc grows to the size of the real moon's disc (84 of the orb's 236)
    if (inner < .99) CutArt.paintMoon(canvas, hero.center, r, color, wax: wax, at: inner, opacity: (1 - inner) * paperA, disc: CutArt.moonDisc + (.877 - CutArt.moonDisc) * grow);
  }

  @override
  bool shouldRepaint(_SpringHero o) =>
      o.hero != hero || o.ringAt != ringAt || o.ang != ang || o.inner != inner || o.wax != wax || o.ringA != ringA || o.paperA != paperA || o.grow != grow || o.color != color;
}

extension _Spring on SetupState {
  SpringColors get sc => SpringColors.setup(Palette.of(context).dark);

  /// how large the 窗花 is on the opening page (the picture has it 300 of 393 wide)
  double _springSlot(Size z) => z.height < 600 ? 180 : (z.height < 720 ? 236 : math.min(318.0, z.width - 64));

  /// "2 月 14 日 至 惊蛰 · 21 天"
  String _springDates() {
    final se = s.springSeason(TodayScreen.clock()) ?? springSeasons.last;
    String md(String k) {
      final d = keyToDate(k);
      return '${d.month} 月 ${d.day} 日';
    }

    return '${md(se.first)} 至 ${se.lastName ?? md(se.last)} · ${se.days} 天';
  }

  /// The opening page: the 窗花 (its place; [_springLayer] draws it), the season's title, its dates and one sentence.
  List<Widget> _springWelcome(String k, _Ink ink, SpringColors c, MediaQueryData mq) => [
        const Spacer(flex: 2),
        _Slot(slotKey(k), _springSlot(mq.size)),
        const SizedBox(height: 6),
        ExcludeSemantics(
          child: AnimatedOpacity(
            key: const ValueKey('obSpinHint'),
            opacity: spun || reduce ? 0 : .8,
            duration: const Duration(milliseconds: 500),
            child: Text('用手指转一转', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.4, letterSpacing: 1, color: ink.link)),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('节后轻断季',
              key: const ValueKey('obSpringTitle'),
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              style: TextStyle(fontFamily: cnSong, fontWeight: FontWeight.w700, fontSize: 44, height: 1.25, letterSpacing: 6, color: c.red)),
        ),
        Padding(padding: const EdgeInsets.only(top: 8), child: Center(child: ExcludeSemantics(child: CustomPaint(size: const Size(150, 11), painter: _Meander(c.red))))),
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(_springDates(), key: const ValueKey('obSpringDates'), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, letterSpacing: .5, color: ink.label2)),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 22),
          child: Text('过年吃得丰盛，慢慢回到节奏。', key: const ValueKey('obSpringLine'), textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, height: 1.35, color: ink.label)),
        ),
        const Spacer(flex: 3),
        _InvitePill(store: s, paper: c),
      ];

  /// The opening page's header: the name in brush writing between two plum blossoms (the real logo comes later).
  Widget _springTop(SpringColors c) => SizedBox(
        height: 56,
        child: Row(children: [
          PaperCut(CutArt.plum, color: c.cut, size: 46),
          Expanded(
            child: Center(
              child: Text('轻伴', key: const ValueKey('obBrand'), textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: cnBrush, fontSize: 40, height: 1.3, letterSpacing: 4, color: c.red)),
            ),
          ),
          PaperCut(CutArt.plum, color: c.cut, size: 46),
        ]),
      );

  /// The plan step's one extra line (Tengbo's words), on a card of darker paper with the season's small mark.
  Widget _springPlanLine(_Ink ink, SpringColors c) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Container(
          key: const ValueKey('obSpringPlan'),
          padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
          decoration: BoxDecoration(color: c.dark ? c.card : const Color(0xFFF4E9D6), borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            PaperCut(CutArt.plum, color: c.cut, size: 40),
            const SizedBox(width: 10),
            Expanded(child: Text('过年吃得丰盛，先从 ${ratio(13, 11)} 或 ${ratio(16, 8)} 慢慢回到节奏。', style: TextStyle(fontSize: 15, height: 1.4, color: ink.label))),
          ]),
        ),
      );

  /// The 窗花 over the pages: where setup's moon would be. A finger turns the ring on the opening page.
  Widget _springLayer() => AnimatedBuilder(
        animation: Listenable.merge([mv, _moon]),
        builder: (context, _) {
          if (_to == null) return const SizedBox.shrink();
          final r = _now(), c = sc, touch = kind == 'wel' && !leaving, fin = kind == 'fin' || kind == 'fly';
          final grow = kind == 'fly' ? 1.0 : (kind == 'fin' ? _glide.transform(mv.value) : 0.0);
          double angle(Offset at) => math.atan2(at.dy - r.width / 2, at.dx - r.width / 2) * 180 / math.pi;
          return Stack(children: [
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: CustomPaint(
                    key: const ValueKey('obCut'),
                    painter: _SpringHero(hero: r, ringAt: fin ? (_ringAt ?? r) : r, ang: _ang, inner: _inner, wax: _wax, ringA: _ringA, paperA: _paperA, grow: grow, color: c.window),
                  ),
                ),
              ),
            ),
            if (touch)
              Positioned.fromRect(
                rect: r,
                child: Listener(
                  key: const ValueKey('obCutTouch'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) {
                    _dragA = angle(e.localPosition);
                    _dragAt = e.timeStamp;
                    _spin = 0;
                    if (!spun) refresh(() => spun = true);
                  },
                  onPointerMove: (e) {
                    final a0 = _dragA;
                    if (a0 == null || reduce) return;
                    final a = angle(e.localPosition);
                    var d = a - a0;
                    if (d > 180) d -= 360;
                    if (d < -180) d += 360;
                    final dt = math.max(8, (e.timeStamp - _dragAt).inMilliseconds) / 1000;
                    _ang = (_ang + d) % 360;
                    _spin = _spin * .6 + (d / dt) * .4;
                    _dragA = a;
                    _dragAt = e.timeStamp;
                  },
                  onPointerUp: (_) {
                    _spin = _spin.clamp(-900.0, 900.0);
                    _dragA = null;
                  },
                  onPointerCancel: (_) => _dragA = null,
                ),
              ),
            // Today's own disc in the season (the ink-wash moon, the gold sun by day) the paper disc turns into, where Today's is
            if (_orbA > .001)
              Positioned(
                left: r.left,
                top: r.top,
                width: 236,
                height: 236,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    // this.fade: a bare `fade` here is core/sun.dart's constant (1/3), which drew this disc at a third
                    // of its strength until 0.284.0
                    opacity: this.fade,
                    key: const ValueKey('obSpringOrb'),
                    duration: const Duration(milliseconds: 350),
                    child: Opacity(
                      opacity: _orbA.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: r.width / 236,
                        alignment: Alignment.topLeft,
                        child: Orb(size: 236, direct: true, p: 1, wane: false, moon: moonV, night: !finSun, full: false, boost: boost, label: L(context, 'The moon.', '月亮。'), ink: true),
                      ),
                    ),
                  ),
                ),
              ),
          ]);
        },
      );
}
