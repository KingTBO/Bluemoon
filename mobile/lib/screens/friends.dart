// The Friends tab, built like the web app's js/friends-ui.js: signed out it shows an example group and Sign in; with no group,
// Start a group and I have an invite code; with one group the tab IS that group; with two or three, one sky card per group
// that opens into the group (and closes back into its card). A group: its name, the last seven days (tap or swipe between
// them), the month's sky with its people as stars, the star you tapped, a summary that counts and never ranks, and one row
// per person. Solo fasting stays the main experience: nothing about Friends appears on Today, Days or Me.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../core/edition.dart';
import '../core/friends.dart';
import '../core/solar_terms.dart';
import '../core/zodiac.dart';
import '../native/haptics.dart';
import '../native/push.dart';
import '../native/sounds.dart';
import '../state/friends.dart';
import '../state/ram.dart';
import '../state/season.dart';
import '../state/store.dart';
import '../ui/avatars.dart';
import '../ui/crown.dart';
import '../ui/icons.dart';
import '../ui/ph.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import '../ui/toast.dart';
import 'days.dart' show Balanced;
import 'friends_sheets.dart';
import 'friends_cheer.dart';
import 'friends_sky.dart';
import 'friends_together.dart';
import 'ram_table.dart';
import 'friends_sky_cn.dart';
import 'friends_spring.dart';
import 'friends_hero.dart';
import '../ui/term_art.dart';
import '../core/qr.dart';
import '../ui/tab_swipe.dart';

const _dow = [['S', '日'], ['M', '一'], ['T', '二'], ['W', '三'], ['T', '四'], ['F', '五'], ['S', '六']];
const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
DateTime _dt(String k) => DateTime(int.parse(k.substring(0, 4)), int.parse(k.substring(5, 7)), int.parse(k.substring(8, 10)), 12);
String frDow(String k, bool zh) => _dow[_dt(k).weekday % 7][zh ? 1 : 0];
String frDayLong(FrWeek w, int i, bool zh) {
  if (i == 6) return zh ? '今天' : 'Today';
  final d = _dt(w.days[i]);
  return zh ? '${d.month} 月 ${d.day} 日' : '${_mon[d.month - 1]} ${d.day}';
}

String personCount(int n, bool zh) => zh ? '$n 人' : '$n ${n == 1 ? 'person' : 'people'}';

/// Places on a group card, in order along one line: six for a small group, ten (a taller card) from six people up.
const _kc6 = [[70, 82], [160, 124], [252, 78], [318, 142], [268, 196], [190, 200]];
const _kc10 = [[48, 76], [118, 116], [188, 76], [258, 116], [318, 76], [314, 176], [244, 212], [174, 176], [104, 212], [40, 176]];

SkyStar _star(FrRow x, List<int> at, {bool? lamp}) => SkyStar(uid: x['user_id'] as String? ?? '', name: x['display_name'] as String? ?? '', avatar: x['avatar'] as String?, disc: frDisc(x), at: at, crown: frCrown(x), streak: frStreak(x), lamp: lamp);

class FriendsScreen extends StatefulWidget {
  final Store store;
  final bool visible;
  const FriendsScreen({super.key, required this.store, required this.visible});
  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> with TickerProviderStateMixin {
  Store get s => widget.store;
  Friends get f => s.friends;
  Timer? _t;
  int _t0 = DateTime.now().millisecondsSinceEpoch; // the sky's fade starts from the Stars look when the tab shows or a group opens
  final _scroll = ScrollController();
  bool _wasIn = false;

  // the card that grows into its group, and back
  late final _grow = AnimationController(vsync: this, duration: const Duration(milliseconds: 540));
  final _cardKeys = <String, GlobalKey>{};
  final _bodyKey = GlobalKey();
  // the scroller keeps its state while the grow and shrink wrap it and let it go again (so nothing inside starts over)
  final _scrollKey = GlobalKey();
  final _rects = <String, Rect>{}; // each card's last frame, so a closing group knows where it is headed from the first frame
  Rect? _from; // the card's frame, in the tab's own coordinates
  String? _growId;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    f.addListener(_changed);
    s.cloud.addListener(_changed);
    _t = Timer.periodic(const Duration(milliseconds: frPollMs), (_) => _tick());
    if (widget.visible) _show();
  }

  @override
  void didUpdateWidget(FriendsScreen old) {
    super.didUpdateWidget(old);
    if (widget.visible && !old.visible) _show();
  }

  @override
  void dispose() {
    f.removeListener(_changed);
    s.cloud.removeListener(_changed);
    _t?.cancel();
    _grow.dispose();
    _pop.dispose();
    _scroll.dispose();
    FrHero.page = null;
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    if (f.lost) {
      f.lost = false;
      Toast.show(context, frErrorText('not_member', Lang.of(context)));
    }
    if (f.badLink) {
      f.badLink = false;
      Toast.show(context, frErrorText('invalid', Lang.of(context)));
    }
    final signed = f.signedIn;
    if (signed != _wasIn) {
      _wasIn = signed;
      // signed in with an invite waiting: its group opens to join once the groups are read
      if (signed && widget.visible) f.refresh().then((_) => _join());
    }
    if (f.linkAt != _link && widget.visible) {
      _link = f.linkAt;
      _join();
    }
    setState(() {});
  }

  int _link = 0;

  /// An invite is waiting (a link opened the app, or one waited through setup or a sign-in): look the group up, then the
  /// sheet that says what joining shares. Signed out, the page itself invites (Sign in to join).
  Future<void> _join() async {
    _link = f.linkAt;
    final code = f.joinCode;
    if (code.isEmpty || !f.signedIn || !mounted || !widget.visible) return;
    if (_sheet) Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
    final row = await f.lookUpInvite();
    if (!mounted || row == null || f.joinCode != code || _sheet) return;
    frConsentSheet(context, s, code, row, open: _openNew);
  }

  bool get _sheet => !(ModalRoute.of(context)?.isCurrent ?? true);

  void _tick() {
    if (!mounted) return;
    f.tick(shown: widget.visible, sheet: _sheet);
    // the painting follows the sky, a minute at a time
    if (widget.visible && FrHero.at(s, Friends.clock())) setState(() {});
  }

  void _show() {
    _t0 = DateTime.now().millisecondsSinceEpoch;
    f.tipOn = false;
    _wasIn = f.signedIn;
    if (f.view != null) f.loadBoard(false);
    f.refresh().then((_) => _join());
    if (f.joinCode.isNotEmpty && !f.signedIn) f.lookUpInvite();
  }

  // ---------- opening and closing a group ----------
  void _open(String id) {
    final k = _cardKeys[id], box = k?.currentContext?.findRenderObject() as RenderBox?, me = context.findRenderObject() as RenderBox?;
    Haptics.play('light');
    if (!f.enter(id)) return;
    _t0 = DateTime.now().millisecondsSinceEpoch;
    if (box != null && me != null && !MediaQuery.of(context).disableAnimations) {
      _from = _rects[id] = box.localToGlobal(Offset.zero, ancestor: me) & box.size;
      _growId = id;
      _closing = false;
      _closed = null;
      _grow.duration = const Duration(milliseconds: 540);
      _grow.forward(from: 0).whenComplete(() {
        if (mounted) setState(() => _from = null);
      });
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {});
    f.loadBoard(true);
  }

  void _close() {
    final v = f.view;
    if (v == null) return;
    Haptics.play('light');
    f.keepWeek();
    f.view = null;
    final reduce = MediaQuery.of(context).disableAnimations;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (!reduce) {
      // the group stays drawn full size over the cards from this very frame (the spring sits at its end, where the card's
      // frame plays no part), so the plain list never shows for a frame before the page starts to shrink
      final at = _grow.isAnimating ? _grow.value : 1.0;
      _grow.stop();
      _grow.value = at;
      _from = _rects[v.id] ?? (Offset.zero & (context.size ?? const Size(1, 1)));
      _growId = v.id;
      _closing = true;
      _closed = v;
      // then the page shrinks back onto its card once the list is laid out again
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _closed != v) return;
        final k = _cardKeys[v.id], box = k?.currentContext?.findRenderObject() as RenderBox?, me = context.findRenderObject() as RenderBox?;
        if (box != null && me != null && box.hasSize) _from = box.localToGlobal(Offset.zero, ancestor: me) & box.size;
        _grow.duration = const Duration(milliseconds: 440);
        _grow.reverse(from: at).whenComplete(() {
          if (mounted && _closed == v) {
            setState(() {
              _from = null;
              _closed = null;
            });
          }
        });
        setState(() {});
      });
    }
    setState(() {});
    f.refresh();
  }

  FrView? _closed; // the group being closed, drawn shrinking onto its card

  // ---------- swiping back from a group to its cards (Tengbo, 2026-12-04) ----------
  // With two or more groups a group lies on top of its cards, like a page on iPhone. A swipe right from the screen's edge
  // (or past the first of the seven days) takes the group off to the right under the finger, the cards showing beneath;
  // letting go lands on one spring, back on the cards or back on the group. Inside a group a swipe never turns the tab:
  // that happens from the cards. The group page sends these drags here in place of the tabs (lib/ui/tab_swipe.dart).
  late final AnimationController _pop = AnimationController.unbounded(vsync: this);
  bool _popping = false; // a finger holds the group
  double _popRaw = 0; // how far the finger has pulled the group, in points
  double _popW = 0; // the tab's width: how far the group goes to be gone
  static final _popSpring = SpringDescription.withDampingRatio(mass: 1, stiffness: 260, ratio: 1);

  void _popStart() {
    if (f.view == null || !mounted) return;
    _popping = true;
    _popW = context.size?.width ?? 0;
    _pop.stop();
    _popRaw = _pop.value * _popW;
    if (_from != null) {
      // still growing out of its card: it is full size from here on
      _grow.stop();
      _from = null;
    }
    setState(() {});
  }

  void _popMove(double dx) {
    if (!_popping || !mounted) return;
    _popRaw += dx;
    if (MediaQuery.of(context).disableAnimations || _popW <= 0) return; // Reduce Motion: nothing follows the finger
    _pop.value = (_popRaw / _popW).clamp(0.0, 1.0);
  }

  void _popEnd(double vx) {
    if (!_popping || !mounted) return;
    _popping = false;
    if (f.view == null) {
      _pop.value = 0;
      return;
    }
    if (MediaQuery.of(context).disableAnimations || _popW <= 0) {
      // Reduce Motion: a clear swipe right goes back to the cards at once
      if (_popRaw > 60 || (vx > 450 && _popRaw > 12)) _leave();
      return;
    }
    // where the group would come to rest by itself (Apple's scroll deceleration): past the middle, it goes
    final p = _pop.value, rest = p + (vx / 1000 * .998 / (1 - .998)) / _popW;
    final go = rest > .5 && vx > -200;
    if (p == 0 && !go) {
      setState(() {});
      return;
    }
    _pop
        .animateWith(SpringSimulation(_popSpring, p, go ? 1 : 0, vx / _popW, tolerance: const Tolerance(distance: .0005, velocity: .005)))
        .whenCompleteOrCancel(() {
      if (!mounted || _popping || _pop.isAnimating) return;
      if (go) {
        _leave();
      } else {
        setState(() => _pop.value = 0);
      }
    });
  }

  /// The group has gone off to the right: the cards it lay on are the tab again.
  void _leave() {
    Haptics.play('light');
    f.keepWeek();
    f.view = null;
    _pop.value = 0;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {});
    f.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), mq = MediaQuery.of(context), zh = Lang.of(context);
    final multi = f.signedIn && f.groups.length > 1;
    final top = math.max(mq.padding.top + 10, 24.0), bottom = 104 + mq.padding.bottom;
    if (f.single && f.view == null) {
      f.enter(f.groups.first['group_id'] as String);
      WidgetsBinding.instance.addPostFrameCallback((_) => f.loadBoard(true));
    }
    if (!f.signedIn) f.view = null;
    final page = f.view != null;
    // 轻伴 (0.344.0): the group, and the page before there is one, stand under the term's painting, which reaches the top of
    // the screen and whose paper reaches its foot; the cards of two or more groups keep the phone's own ground
    final hero = FrHero.show(context, s, Friends.clock()), heroish = hero && (page || !f.signedIn || f.groups.isEmpty);
    final look = hero ? FrHeroLook.of(s, Friends.clock(), dim: pal.dark) : null;
    // the sheets opened from this page take its paper (only while it is the page on screen)
    FrHero.page = widget.visible && heroish ? look : null;
    // the first time a group is on screen on this phone, the system asks once about notifications (cheers); never on Today
    if (page && widget.visible && !Push.i.asked && Push.i.ready) WidgetsBinding.instance.addPostFrameCallback((_) => Push.i.askOnce());
    Widget scroller(Widget child, {Key? key, ScrollController? ctl, double cut = 0, bool bare = false}) => LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        key: key,
        controller: ctl,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: bare ? EdgeInsets.zero : EdgeInsets.fromLTRB(0, top, 0, bottom - cut),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: bare ? box.maxHeight : math.max(0, box.maxHeight - top - bottom + cut)),
          child: DefaultTextStyle(style: TextStyle(fontFamily: kFont, fontSize: 17, color: pal.label, letterSpacing: -.2), child: child),
        ),
      ),
    );
    Widget content;
    if (!f.signedIn) {
      content = look != null ? _first(context, look, bottom, signedOut: true) : _empty(context, signedOut: true);
    } else if (page) {
      final group = _GroupPage(key: ValueKey('frPage-${f.view!.id}'), s: s, t0: _t0, onBack: multi ? _close : null, look: look, foot: bottom);
      content = multi ? TabSwipe(start: _popStart, move: _popMove, end: _popEnd, child: group) : group;
    } else if (f.groups.isEmpty) {
      content = look != null ? _first(context, look, bottom, signedOut: false) : _empty(context, signedOut: false);
    } else {
      content = _cards(context);
    }
    // the empty states' last button sits 107 points above the screen's foot, as on the web (its own 10-point margin included)
    final emptyish = !f.signedIn || (!page && f.groups.isEmpty);
    Widget body = scroller(content, key: _scrollKey, ctl: _scroll, cut: emptyish ? 7 : 0, bare: heroish);
    // behind the painting and its paper: the sky's own top colour above and the paper below, for a pull past either end
    if (heroish) {
      body = Stack(children: [
        Positioned.fill(child: Column(children: [Expanded(child: ColoredBox(color: look!.sky.bands.first)), Expanded(child: ColoredBox(color: look.paper))])),
        Positioned.fill(child: body),
      ]);
    }
    // the card grows into the group (or the group shrinks back onto it): the page's frame moves from the card's on one spring
    if (_from != null && (page || _closed != null)) {
      final under = _closing ? null : _cardsBehind(context, scroller);
      final pageW = _closing ? scroller(_GroupPage(s: s, t0: _t0, onBack: () {}, frozen: _closed, look: look, foot: bottom), bare: hero) : body;
      final list = body; // the cards, settling back behind the shrinking group (held here: [body] is about to wrap them)
      body = LayoutBuilder(builder: (context, box) {
        final full = Offset.zero & box.biggest, a = _from!;
        return AnimatedBuilder(
          animation: _grow,
          builder: (context, _) {
            final t = const Cubic(.32, .72, 0, 1).transform(_grow.value), k = a.width / full.width;
            final sc = k + (1 - k) * t, dx = a.left * (1 - t), dy = a.top * (1 - t);
            final clipH = (a.height / k) * (1 - t) + full.height * t, rad = (32 / k) * (1 - t);
            final cardBg = SkyInk.of(context).sky.first;
            return Stack(children: [
              if (_closing)
                Positioned.fill(child: Opacity(opacity: (.4 + .6 * (1 - t)).clamp(0, 1), child: Transform.scale(scale: .97 + .03 * (1 - t), child: IgnorePointer(child: list))))
              else if (under != null)
                Positioned.fill(child: IgnorePointer(child: Opacity(opacity: 1 - .65 * t, child: Transform.scale(scale: 1 - .04 * t, child: under)))),
              Positioned(
                left: 0,
                top: 0,
                width: full.width,
                height: full.height,
                child: IgnorePointer(
                  ignoring: _closing,
                  child: Opacity(
                    opacity: _closing ? (t < .4 ? t / .4 : 1) : 1,
                    child: Transform(
                      transform: Matrix4.identity()
                        ..translateByDouble(dx, dy, 0, 1)
                        ..scaleByDouble(sc, sc, 1, 1),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(rad),
                        child: Align(
                          alignment: Alignment.topCenter,
                          heightFactor: (clipH / full.height).clamp(0.0, 1.0),
                          child: ColoredBox(color: Color.lerp(cardBg, pal.bg, t)!, child: SizedBox(width: full.width, height: full.height, child: pageW)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // the card's own face fades as the page grows out of it
              if (!_closing && _grow.value < .4 && _growId != null)
                Positioned.fromRect(rect: a, child: IgnorePointer(child: Opacity(opacity: (1 - _grow.value / .37).clamp(0, 1), child: _card(context, f.groups.firstWhere((g) => g['group_id'] == _growId, orElse: () => const {}), face: true)))),
            ]);
          },
        );
      });
    }
    // a group on top of its cards follows a finger off to the right, the cards coming in beneath it
    if (multi && page && _from == null) {
      final pageW = body, w = _popW;
      body = AnimatedBuilder(
        animation: _pop,
        builder: (context, _) {
          final p = _pop.value.clamp(0.0, 1.0);
          return Stack(children: [
            if (p > 0) ...[
              Positioned.fill(child: IgnorePointer(child: Transform.translate(offset: Offset(-w * .3 * (1 - p), 0), child: _cardsBehind(context, scroller)))),
              Positioned.fill(child: IgnorePointer(child: ColoredBox(color: const Color(0xFF000000).withValues(alpha: (pal.dark ? .3 : .1) * (1 - p))))),
            ],
            Positioned.fill(
              child: Transform.translate(
                offset: Offset(w * p, 0),
                child: DecoratedBox(
                  decoration: BoxDecoration(color: pal.bg, boxShadow: p > 0 ? [BoxShadow(color: const Color(0xFF000000).withValues(alpha: .18 * (1 - p)), blurRadius: 18)] : null),
                  child: pageW,
                ),
              ),
            ),
          ]);
        },
      );
    }
    return PopScope(
      canPop: !(widget.visible && multi && page),
      onPopInvokedWithResult: (did, _) {
        if (!did && f.view != null) _close();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        // over the painting the clock and the battery go by the sky behind them
        value: (heroish ? look!.artDark : pal.dark) ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: ColoredBox(color: pal.bg, child: Semantics(label: zh ? dz('朋友') : 'Friends', container: true, child: KeyedSubtree(key: _bodyKey, child: body))),
      ),
    );
  }

  /// The list of cards drawn behind a group while it grows out of its card.
  Widget? _cardsBehind(BuildContext context, Widget Function(Widget, {Key? key, ScrollController? ctl, double cut}) scroller) =>
      f.groups.length > 1 ? scroller(_cards(context, still: true)) : null;

  // ---------- signed out, and no group yet ----------
  Widget _empty(BuildContext context, {required bool signedOut}) {
    final pal = Palette.of(context), zh = Lang.of(context);
    String l(String en, String z) => zh ? z : en;
    final small = MediaQuery.of(context).size.height <= 640;
    final showCta = signedOut || f.at > 0 || f.err.isNotEmpty;
    // opened from a friend's invite link while signed out: the page says which group (the web app's .fr-hero and its words)
    final iv = signedOut ? f.invited : null;
    final upper = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (iv != null)
        const Padding(
          key: ValueKey('frHero'),
          padding: EdgeInsets.fromLTRB(0, 56, 0, 24),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            FrDiscView(kind: 'empty', size: 44),
            SizedBox(width: 16),
            FrDiscView(kind: 'wedge', fill: .55, size: 44),
            SizedBox(width: 16),
            FrDiscView(kind: 'full', size: 44),
          ]),
        )
      else
        Center(child: Padding(padding: const EdgeInsets.only(bottom: 12), child: _demo(context))),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 264),
            child: Text(iv != null ? l('You’re invited to “${iv['group_name'] ?? ''}”', '你受邀加入“${iv['group_name'] ?? ''}”') : signedOut ? l('Fast with friends', dz('和朋友一起断食')) : l('Fast together, when you want company', '想有人陪的时候，就一起断食。'),
                key: const ValueKey('frH'), textAlign: TextAlign.center, style: TextStyle(fontSize: 22, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: zh ? 0 : -.33, color: pal.label)),
          ),
        ),
      ),
      if (signedOut || f.at > 0 || f.err.isNotEmpty)
        Padding(
          padding: EdgeInsets.fromLTRB(24, 0, 24, small ? 12 : 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 270),
              child: Balanced(
                iv != null
                    ? l('Sign in to join. Only Friends needs an account.', dz('登录后即可加入。只有朋友功能需要账号。'))
                    : signedOut
                        ? l('A private group, by invite only. See who is fasting today and cheer them on.', '私密小组，仅限邀请。看看今天谁在断食，互相加油。')
                        : l('Start a group and send one link.', '建一个小组，发一个链接。'),
                style: TextStyle(fontSize: 15, height: 1.4, color: pal.label2, letterSpacing: -.2),
              ),
            ),
          ),
        ),
      if (!signedOut && f.err.isNotEmpty && f.at == 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Text(frErrorText(f.err, zh), key: const ValueKey('frErr'), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, color: pal.label2)),
        ),
    ]);
    final lower = Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (signedOut && iv == null)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
                child: _Narrow(max: 233, child: Balanced(l('Friends is the only part of Bluemoon that needs an account.', dz('轻伴里只有朋友功能需要账号。')), style: TextStyle(fontSize: 13, height: 1.4, color: pal.label2, letterSpacing: -.1))),
              ),
            if (signedOut)
              Btn(iv != null ? l('Sign in to join', '登录并加入') : l('Sign in', '登录'), key: const ValueKey('frSignIn'), onTap: () => frSignInSheet(context, s))
            else ...[
              Btn(l('Start a group', '建一个小组'), key: const ValueKey('frNew'), onTap: () => frNewGroup(context, s, open: _openNew)),
              Padding(padding: const EdgeInsets.only(top: 2), child: Btn(l('I have an invite code', '我有邀请码'), key: const ValueKey('frCode'), quiet: true, onTap: () => frCodeSheet(context, s, open: _openNew))),
            ],
          ]),
        );
    // the buttons sit at the foot of the screen, below everything else (the web app's .fr-empty .fr-cta{margin-top:auto})
    return _Fill(top: upper, bottom: showCta ? lower : const SizedBox.shrink());
  }

  /// 轻伴 (0.344.0): the page before there is a group, and before signing in, under the term's painting. The words and the
  /// buttons are the page's own (above); the painting stands where the made-up group stood, and the paper rests on the
  /// foot of the screen.
  Widget _first(BuildContext context, FrHeroLook look, double foot, {required bool signedOut}) {
    final mq = MediaQuery.of(context), day = termOfDay(f.today());
    final showCta = signedOut || f.at > 0 || f.err.isNotEmpty;
    final iv = signedOut ? f.invited : null;
    final ink = look.ink, quiet = ink.withValues(alpha: .64);
    // the sentence breaks at its comma, so no character is left alone on a line
    final h = iv != null ? '你受邀加入“${iv['group_name'] ?? ''}”' : signedOut ? dz('和朋友一起断食') : '想有人陪的时候，\n就一起断食。';
    final upper = Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // the large line is the page's voice; a long one (a group's name, the sentence) steps down so it stays on two lines
        FrHeroLines(h, key: const ValueKey('frH'), style: TextStyle(fontSize: iv != null ? 28 : signedOut ? 36 : 32, height: 1.25, fontWeight: FontWeight.w700, color: ink)),
        if (showCta)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: FrHeroLines(
              iv != null ? dz('登录后即可加入。只有朋友功能需要账号。') : signedOut ? '私密小组，仅限邀请。看看今天谁在断食，互相加油。' : '建一个小组，发一个链接。',
              style: TextStyle(fontSize: 15, height: 1.5, color: quiet),
            ),
          ),
        if (!signedOut && f.err.isNotEmpty && f.at == 0)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(frErrorText(f.err, true), key: const ValueKey('frErr'), style: TextStyle(fontSize: 15, height: 1.4, color: quiet)),
          ),
      ]),
    );
    final lower = Padding(
      padding: const EdgeInsets.fromLTRB(8, 20, 8, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (signedOut && iv == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(dz('轻伴里只有朋友功能需要账号。'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.4, color: quiet)),
          ),
        if (signedOut)
          Btn(iv != null ? '登录并加入' : '登录', key: const ValueKey('frSignIn'), onTap: () => frSignInSheet(context, s))
        else ...[
          Btn('建一个小组', key: const ValueKey('frNew'), onTap: () => frNewGroup(context, s, open: _openNew)),
          Padding(padding: const EdgeInsets.only(top: 2), child: Btn('我有邀请码', key: const ValueKey('frCode'), quiet: true, onTap: () => frCodeSheet(context, s, open: _openNew))),
        ],
      ]),
    );
    return LayoutBuilder(builder: (context, box) {
      final k = box.maxWidth / TermArt.w, high = box.minHeight;
      // the paper begins no lower than the painting's own foot, and never covers the Moon or the Sun
      final most = (FrHero.firstTop * k).roundToDouble(), least = math.min(most, ((TermArt.disc.dy + TermArt.r + 14) * k).roundToDouble());
      return Stack(children: [
        Positioned(left: 0, right: 0, top: 0, child: FrHeroTop(day: day, look: look, height: most + FrHero.radius + 8, top: mq.padding.top, onTerms: () => frTermsSheet(context, day))),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: high),
          child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(height: least),
            FrHeroSheet(
              look: look,
              minHeight: math.max(0, high - most),
              child: Padding(
                padding: EdgeInsets.only(top: 28, bottom: foot - (showCta ? 7 : 0)),
                child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.stretch, children: [upper, if (showCta) lower]),
              ),
            ),
          ]),
        ),
      ]);
    });
  }

  /// After a group is made or joined: straight into it.
  void _openNew(String gid) {
    if (!mounted) return;
    f.enter(gid);
    _t0 = DateTime.now().millisecondsSinceEpoch;
    setState(() {});
    f.loadBoard(true);
  }

  /// An example group for the empty states: the same sky with five made-up people and two open places, marked "Example".
  /// It is a picture, not a control, and screen readers skip it.
  Widget _demo(BuildContext context) {
    final zh = Lang.of(context);
    String l(String en, String z) => zh ? z : en;
    const fw = (kind: 'wedge', fill: .8), fm = (kind: 'wedge', fill: .45), fa = (kind: 'wedge', fill: .2);
    final p = [
      SkyStar(uid: 'd1', name: l('Maya', '小雅'), avatar: 'lantern', disc: fw, at: const [62, 62]),
      SkyStar(uid: 'd2', name: l('Mei', '阿梅'), avatar: 'crescent', disc: fm, at: const [150, 100]),
      SkyStar(uid: 'd3', name: l('Arjun', '大伟'), avatar: 'sunrise', disc: fa, at: const [102, 178]),
      SkyStar(uid: 'd4', name: l('Lena', '莉娜'), avatar: 'redsun', disc: const (kind: 'full', fill: 1), at: const [216, 168]),
      SkyStar(uid: 'd5', name: l('Sam', '小山'), avatar: 'star', disc: const (kind: 'empty', fill: 0), at: const [290, 86]),
    ];
    return ExcludeSemantics(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (c, b) => SizedBox(
            width: math.min(358, b.maxWidth - 32),
            child: FrSky(
              key: const ValueKey('frDemo'),
              h: 288,
              stars: p,
              seats: const [[310, 190], [240, 238]],
              title: l('Morning crew', '晨间小队'),
              sub: l('3 fasting now', '3 人断食中'),
              card: true,
              topRight: SkyPill(l('Example', '示例'), small: true),
            ),
          ),
        ),
      ),
    );
  }

  // ---------- two or three groups: one sky card each ----------
  Widget _cards(BuildContext context, {bool still = false}) {
    final pal = Palette.of(context), zh = Lang.of(context);
    String l(String en, String z) => zh ? z : en;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < f.groups.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            _card(context, f.groups[i], still: still),
          ],
        ]),
      ),
      if (f.groups.length < frMaxGroups)
        Group(children: [
          _row(context, 'frNewRow', Ph.cn(Ph.plus, _plusD), 'gold', l('New group', '新建小组'), () => frNewGroup(context, s, open: _openNew)),
          _row(context, 'frCodeRow', Ph.cn(Ph.key, _linkD), 'gold', l('Join with a code', '用邀请码加入'), () => frCodeSheet(context, s, open: _openNew)),
        ]),
      if (f.err.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 16),
          child: Text(frErrorText(f.err, zh), style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2)),
        ),
    ]);
  }

  Widget _card(BuildContext context, FrRow g, {bool still = false, bool face = false}) {
    final zh = Lang.of(context), id = g['group_id'] as String? ?? '';
    final n = (g['member_count'] as num?)?.toInt() ?? 1, fasting = (g['fasting'] as num?)?.toInt() ?? 0;
    final sub = '${personCount(n, zh)} · ${fasting > 0 ? (zh ? '$fasting 人断食中' : '$fasting fasting now') : (zh ? '今天安静' : 'Quiet today')}';
    final w = f.wk[id], rows0 = w?.b[6] ?? const <FrRow>[];
    final rows = [...rows0.where((r) => r['is_me'] == true), ...rows0.where((r) => r['is_me'] != true)];
    final big = math.max(rows.length, n) > 6, pts = big ? _kc10 : _kc6, h = big ? 330.0 : 262.0, nn = math.min(rows.length, pts.length);
    final sg = signAt(f.today()), ink = SkyInk.of(context);
    final sky = FrSky(
      h: h,
      maxW: 9999,
      stars: [for (var i = 0; i < nn; i++) _star(rows[i], pts[i])],
      seats: n >= frMaxMembers ? const [] : pts.sublist(math.min(math.max(nn, 1), pts.length), pts.length),
      title: g['name'] as String? ?? '',
      sub: sub,
      card: true,
      bigCap: true,
      lit: !(isChina ? s.springLook(Friends.clock()) : s.ramMode(Friends.clock())) && frSkyLit(rows0),
      topRight: SkyPill(isChina ? termOfDay(f.today()).term.zh : zh ? '${sg.zh}星空' : '${sg.en} sky'),
      bottomRight: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: ink.lab, shape: BoxShape.circle),
        child: Padding(padding: const EdgeInsets.only(left: 2), child: SizedBox(width: 8, height: 13, child: LineIcon(LineIcon.chev, size: 8, box: 8, stroke: 2.2, color: ink.plab))),
      ),
    );
    if (face) return sky;
    final key = still ? null : (_cardKeys[id] ??= GlobalKey());
    return Semantics(
      button: true,
      label: '${g['name']}, $sub',
      excludeSemantics: true,
      child: Pressable(key: ValueKey('frCard-$id'), scale: .98, onTap: () => _open(id), child: KeyedSubtree(key: key, child: Opacity(opacity: _from != null && _growId == id && !_closing ? 0 : 1, child: sky))),
    );
  }

  Widget _row(BuildContext context, String key, String d, String tone, String label, VoidCallback onTap) {
    final pal = Palette.of(context);
    return Pressable(
      key: ValueKey(key),
      onTap: () {
        Haptics.play('light');
        onTap();
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 48), // the web app's .row
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          FrMi(d, tone),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: TextStyle(fontSize: 17, color: pal.label))),
        ]),
      ),
    );
  }
}

const _plusD = 'M12 5v14M5 12h14';
const _linkD = 'M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1M14 10a4 4 0 0 0-5.7 0l-3 3A4 4 0 0 0 11 18.7l1-1';

/// The web app's 32ch text measure.
class _Narrow extends StatelessWidget {
  final Widget child;
  final double max;
  const _Narrow({required this.child, this.max = 270});
  @override
  Widget build(BuildContext context) => Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: max), child: child));
}

/// [top] at the top and [bottom] at the foot of at least the height it is given (the scroll view's), like the web app's
/// .fr-empty with its buttons pushed down by margin-top:auto; taller content simply follows on.
class _Fill extends MultiChildRenderObjectWidget {
  _Fill({required Widget top, required Widget bottom}) : super(children: [top, bottom]);
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFill();
}

class _FillData extends ContainerBoxParentData<RenderBox> {}

class _RenderFill extends RenderBox with ContainerRenderObjectMixin<RenderBox, _FillData>, RenderBoxContainerDefaultsMixin<RenderBox, _FillData> {
  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FillData) child.parentData = _FillData();
  }

  @override
  void performLayout() {
    final c = BoxConstraints.tightFor(width: constraints.maxWidth), top = firstChild!, bot = lastChild!;
    top.layout(c, parentUsesSize: true);
    bot.layout(c, parentUsesSize: true);
    final h = math.max(constraints.minHeight, top.size.height + bot.size.height);
    size = constraints.constrain(Size(constraints.maxWidth, h));
    (top.parentData as _FillData).offset = Offset.zero;
    (bot.parentData as _FillData).offset = Offset(0, size.height - bot.size.height);
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => defaultHitTestChildren(result, position: position);
}

// ---------- a group ----------
class _GroupPage extends StatefulWidget {
  final Store s;
  final int t0;
  final VoidCallback? onBack;
  final FrView? frozen; // drawn while it shrinks back onto its card

  /// 轻伴 (0.344.0): the page under the term's painting, in that minute's colours; [foot] is the room the tab bar takes.
  final FrHeroLook? look;
  final double foot;
  const _GroupPage({super.key, required this.s, required this.t0, this.onBack, this.frozen, this.look, this.foot = 0});
  @override
  State<_GroupPage> createState() => _GroupPageState();
}

class _GroupPageState extends State<_GroupPage> with TickerProviderStateMixin {
  Friends get f => widget.s.friends;
  FrView get v => widget.frozen ?? f.view!;

  // the one-time tip under ••• ("More groups")
  final _tipKey = GlobalKey(), _headKey = GlobalKey(), _stackKey = GlobalKey();
  double? _tipTop;
  late final _tipIn = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  late final _tipOut = AnimationController(vsync: this, duration: const Duration(milliseconds: 180));
  bool _tipFirst = false;

  // swiping between days
  late final _slide = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  double _dx = 0; // the page following the finger
  bool _live = false, _track = false;
  Offset _p0 = Offset.zero;
  double _vx = 0;
  int? _from; // the day being left, while the two days slide side by side
  double _fromDx = 0;
  int _dir = 0;
  late final _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  double _backFrom = 0;

  // the lit sky's one moment (0.259.0): the lines are drawn once, with the goal sound, the first time today's lit sky is seen
  late final _litIn = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600), value: 1);

  /// Whether this group's sky can be lit at all: not the Ramadan lanterns and not 轻伴's 花灯, which have their own light.
  bool get _litLook {
    final now = Friends.clock();
    return !(isChina ? widget.s.springLook(now) : widget.s.ramMode(now));
  }

  void _litMoment() {
    final t = f.today();
    if (widget.frozen != null || !_litLook || v.wk.today != t || !frSkyLit(v.wk.b[6]) || f.litSeen[v.id] == t) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // only in front of the person: never while another tab shows (the cheers' rule)
      if (!mounted || !TickerMode.valuesOf(context).enabled || f.litSeen[v.id] == t) return;
      f.litSeen[v.id] = t;
      f.save();
      if (v.wk.day != 6) return; // looking at another day: the sky is simply lit when they come back
      if (!MediaQuery.of(context).disableAnimations) _litIn.forward(from: 0);
      Sounds.play('goal');
      Haptics.play('success');
    });
  }

  @override
  void dispose() {
    _tipIn.dispose();
    _tipOut.dispose();
    _slide.dispose();
    _back.dispose();
    _litIn.dispose();
    super.dispose();
  }

  void _tipAway() {
    if (!f.tipOn) return;
    f.tipOn = false;
    f.tip = 1;
    f.save();
    if (MediaQuery.of(context).disableAnimations) {
      setState(() {});
      return;
    }
    _tipOut.forward(from: 0).whenComplete(() {
      if (mounted) setState(() => _tipOut.value = 0);
    });
    setState(() => _tipGoing = true);
  }

  bool _tipGoing = false;

  void _measureTip() {
    final h = _headKey.currentContext?.findRenderObject() as RenderBox?, st = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (h == null || st == null) return;
    final y = h.localToGlobal(Offset(0, h.size.height), ancestor: st).dy - 10;
    if (_tipTop != y && mounted) setState(() => _tipTop = y);
  }

  // ---------- days ----------
  void _go(int i, double dx) {
    final w = v.wk;
    if (i < 0 || i > 6 || i == w.day) return;
    final reduce = MediaQuery.of(context).disableAnimations;
    _dir = i > w.day ? 1 : -1;
    _from = reduce ? null : w.day;
    _fromDx = dx;
    w.day = i;
    Haptics.play('select');
    if (w.b[i] == null) f.loadBoard(false);
    _dx = 0;
    _slide.duration = Duration(milliseconds: reduce ? 180 : 520);
    _slide.forward(from: 0).whenComplete(() {
      if (mounted) setState(() => _from = null);
    });
    setState(() {});
  }

  static double _band(double x, double d) {
    final a = x.abs();
    return (x < 0 ? -1 : 1) * (1 - 1 / (a * .55 / d + 1)) * d;
  }

  double _downX = 100; // where the finger first touched (a drag is only known 18 points later)

  void _down(PointerDownEvent e) {
    _downX = e.position.dx;
    if (f.tipOn) {
      final tb = _tipKey.currentContext?.findRenderObject() as RenderBox?;
      final inside = tb != null && (tb.localToGlobal(Offset.zero) & tb.size).contains(e.position);
      if (!inside) _tipAway();
    }
  }

  // A sideways drag the seven days have no use for goes on to the tabs (lib/ui/tab_swipe.dart), so the same finger turns
  // the tab instead: one that starts at the screen's edge, and one that pulls past today or past the first day.
  bool _hand = false;

  // With two or more groups the drags it hands on go back to the cards instead (see _FriendsScreenState._popStart), and
  // only the ones to the right: past today a swipe left just gives a little, as the group's last page.
  bool get _pushed => widget.onBack != null;

  void _dragStart(DragStartDetails d, double width, bool created) {
    // a swipe from the screen's edge changes tabs, or with two or more groups, from the left edge goes back to the cards
    _track = !created && !(_downX < 20 || (!_pushed && _downX > width - 20));
    _hand = false;
    if (!_track) {
      final ts = TabSwipe.of(context);
      if (ts != null) {
        _hand = true;
        ts.start();
      }
    }
    _p0 = d.globalPosition;
    _live = false;
    _vx = 0;
    if (_from != null) {
      _slide.value = 1;
      _from = null;
    }
  }

  void _dragUpdate(DragUpdateDetails d, double width) {
    if (_hand) {
      TabSwipe.of(context)?.move(d.delta.dx);
      return;
    }
    if (!_track) return;
    var mx = d.globalPosition.dx - _p0.dx;
    if (!_live) {
      if (mx.abs() < 10) return;
      final ts = TabSwipe.of(context), day = v.wk.day;
      if (ts != null && ((mx > 0 && day <= 0) || (mx < 0 && day >= 6 && !_pushed))) {
        // past the last day on this side: the tabs take the finger from where it is
        _hand = true;
        ts.start();
        ts.move(mx > 0 ? mx - 8 : mx + 8);
        return;
      }
      _live = true;
      _p0 = _p0.translate(mx > 0 ? 8 : -8, 0);
      mx = d.globalPosition.dx - _p0.dx;
    }
    final day = v.wk.day, end = (mx > 0 && day <= 0) || (mx < 0 && day >= 6);
    if (!MediaQuery.of(context).disableAnimations) setState(() => _dx = end ? _band(mx, width) : mx);
    if (MediaQuery.of(context).disableAnimations) _dx = mx;
  }

  void _dragEnd(DragEndDetails d) {
    if (_hand) {
      _hand = false;
      TabSwipe.of(context)?.end(d.velocity.pixelsPerSecond.dx);
      return;
    }
    if (!_track || !_live) return;
    _live = false;
    _vx = d.velocity.pixelsPerSecond.dx / 1000;
    final dx = _dx, dir = dx > 0 ? -1 : 1, tgt = v.wk.day + dir, fast = _vx.abs() > .45 && _vx * dx > 0 && dx.abs() > 12;
    if (tgt >= 0 && tgt <= 6 && (dx.abs() > 60 || fast)) {
      _go(tgt, MediaQuery.of(context).disableAnimations ? 0 : dx);
      return;
    }
    if (dx != 0 && !MediaQuery.of(context).disableAnimations) {
      _backFrom = dx;
      _back.forward(from: 0);
    }
    setState(() => _dx = 0);
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context), w = v.wk, b = w.b[w.day];
    String l(String en, String z) => zh ? z : en;
    final created = b != null && b.length == 1, n = b?.length ?? v.n;
    final fasting = b == null ? 0 : frFastingNow(b);
    final one = f.groups.length < 2;
    var tip = false;
    if (widget.frozen == null && one && b != null && (f.tipOn || (f.tip == 0 && ModalRoute.of(context)?.isCurrent != false))) {
      _tipFirst = !f.tipOn;
      if (_tipFirst) {
        f.tipOn = true;
        f.tip = 1;
        f.save();
        if (!MediaQuery.of(context).disableAnimations) _tipIn.forward(from: 0);
      }
      tip = true;
    }
    if (tip || _tipGoing) WidgetsBinding.instance.addPostFrameCallback((_) => _measureTip());
    final hero = widget.look;
    final litNow = !created && w.day == 6 && _litLook && frSkyLit(b);
    // under the painting one line says the chosen day, under the name, and nothing says it again over the rows
    final sub = hero != null && !created
        ? (b == null ? personCount(n, zh) : frSummary(b, frDayLong(w, w.day, zh), zh)) + (litNow ? ' · ${frLitText(zh, cn: isChina)}' : '')
        : created ? l('Just you for now', '现在只有你') : personCount(n, zh) + (litNow ? ' · ${frLitText(zh, cn: isChina)}' : !created && b != null && w.day == 6 ? ' · ${fasting > 0 ? l('$fasting fasting now', '$fasting 人断食中') : l('Quiet today', '今天安静')}' : '');
    final litC = isChina ? ((hero?.dark ?? pal.dark) ? const Color(0xFFE0685C) : CnInk.seal) : (pal.dark ? const Color(0xFFFFCC4D) : const Color(0xFFA96F00));
    _litMoment();
    final head = hero != null ? const SizedBox.shrink() : Padding(
      key: _headKey,
      padding: EdgeInsets.fromLTRB(16, one ? 8 : 0, 16, 20),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(v.name, key: const ValueKey('frName'), style: TextStyle(fontSize: 28, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: zh ? 0 : -.56, color: pal.label)),
            const SizedBox(height: 2),
            if (litNow)
              Text.rich(
                TextSpan(text: '${personCount(n, zh)} · ', children: [TextSpan(text: frLitText(zh, cn: isChina), style: TextStyle(color: litC, fontWeight: FontWeight.w600))]),
                key: const ValueKey('frSub'),
                semanticsLabel: sub,
                style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2, letterSpacing: -.1),
              )
            else
              Text(sub, key: const ValueKey('frSub'), style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2, letterSpacing: -.1)),
          ]),
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            if (!created) ...[
              _Pill(key: const ValueKey('frInvite'), label: l('Invite', '邀请'), onTap: () => frInviteSheet(context, widget.s, v.id, v.name)),
              const SizedBox(width: 8),
            ],
            _Pill(
              key: const ValueKey('frMore'),
              semantics: l('Group settings', '小组设置'),
              onTap: () {
                if (f.tipOn) _tipAway();
                frSettingsSheet(context, widget.s);
              },
              child: CustomPaint(size: const Size.square(20), painter: _Dots(pal.label)),
            ),
          ]),
        ),
      ]),
    );
    final strip = created
        ? null
        : Padding(
            padding: hero != null ? const EdgeInsets.fromLTRB(16, 0, 16, 14) : const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Semantics(
              label: l('Days', '日子'),
              container: true,
              child: Row(children: [
                for (var i = 0; i < 7; i++) ...[
                  if (i > 0) const SizedBox(width: 2),
                  Expanded(child: _DayBtn(key: ValueKey('frDay$i'), dow: frDow(w.days[i], zh), n: int.parse(w.days[i].substring(8, 10)), on: i == w.day, lit: _litLook && frSkyLit(w.b[i]) ? litC : null, label: frDayLong(w, i, zh) + (_litLook && frSkyLit(w.b[i]) ? l(', sky lit', '，星空点亮') : ''), onTap: () => _go(i, 0))),
                ],
              ]),
            ),
          );
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth;
      final pager = AnimatedBuilder(
        animation: Listenable.merge([_slide, _back]),
        builder: (context, _) {
          final reduce = MediaQuery.of(context).disableAnimations;
          final t = const Cubic(.22, 1, .36, 1).transform(_slide.value);
          final cur = _body(context, w.day);
          if (_from != null && !reduce) {
            final old = _body(context, _from!);
            return Stack(clipBehavior: Clip.none, children: [
              Transform.translate(offset: Offset((_dir * width + _fromDx) * (1 - t), 0), child: cur),
              Positioned(left: 0, right: 0, top: 0, child: IgnorePointer(child: Transform.translate(offset: Offset(_fromDx + (-_dir * width - _fromDx) * t, 0), child: old))),
            ]);
          }
          if (_from == null && _slide.isAnimating && reduce) return Opacity(opacity: _slide.value, child: cur);
          final back = _back.isAnimating ? _backFrom * (1 - const Cubic(.22, 1, .36, 1).transform(_back.value)) : 0.0;
          return Transform.translate(offset: Offset(_dx + back, 0), child: cur);
        },
      );
      final swipe = GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: created && !_pushed ? null : (d) => _dragStart(d, width, created),
        onHorizontalDragUpdate: created && !_pushed ? null : (d) => _dragUpdate(d, width),
        onHorizontalDragEnd: created && !_pushed ? null : _dragEnd,
        onHorizontalDragCancel: created && !_pushed
            ? null
            : () {
                if (_hand) {
                  _hand = false;
                  TabSwipe.of(context)?.end(0);
                }
                _live = false;
                setState(() => _dx = 0);
              },
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [?strip, pager]),
      );
      final tipW = (tip || _tipGoing) && _tipTop != null
          ? Positioned(
              right: 16,
              top: _tipTop,
              width: math.min(290, width - 32),
              child: AnimatedBuilder(
                animation: Listenable.merge([_tipIn, _tipOut]),
                builder: (context, child) {
                  final reduce = MediaQuery.of(context).disableAnimations;
                  if (_tipGoing && !f.tipOn) {
                    if (!_tipOut.isAnimating) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) setState(() => _tipGoing = false);
                      });
                    }
                    final k = Curves.easeIn.transform(_tipOut.value);
                    return IgnorePointer(child: Opacity(opacity: 1 - k, child: Transform.scale(scale: 1 - .08 * k, alignment: const Alignment(.85, -1), child: child)));
                  }
                  final k = reduce || !_tipIn.isAnimating && _tipIn.value == 0 ? 1.0 : const _TipSpring().transform(_tipIn.value);
                  return Opacity(opacity: _tipIn.value == 0 && !reduce ? 1 : _tipIn.value.clamp(0, 1), child: Transform.scale(scale: .6 + .4 * k, alignment: const Alignment(.85, -1), child: child));
                },
                child: _Tip(key: _tipKey, onClose: () {
                  Haptics.play('light');
                  _tipAway();
                }),
              ),
            )
          : null;
      if (hero != null) return _heroPage(context, hero, box, swipe, tipW, sub: sub, litNow: litNow, litC: litC, created: created);
      return Listener(
        behavior: HitTestBehavior.translucent, // also in the side margins, where only the swipe below is touched
        onPointerDown: _down,
        child: Stack(key: _stackKey, clipBehavior: Clip.none, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (widget.onBack != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Pressable(
                    key: const ValueKey('frBack'),
                    scale: .97,
                    onTap: widget.onBack!,
                    child: SizedBox(
                      height: 44,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        SizedBox(width: 10, height: 17, child: CustomPaint(painter: _BackChev(pal.label2))),
                        const SizedBox(width: 6),
                        Text(l('Friends', dz('朋友')), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: pal.label2)),
                        const SizedBox(width: 8),
                      ]),
                    ),
                  ),
                ),
              ),
            head,
            swipe,
          ]),
          ?tipW,
        ]),
      );
    });
  }

  /// 轻伴 (0.344.0): the group under its term's painting. The painting reaches the top of the screen, with the way back, 邀请 and
  /// the three dots on it as glass and the term's name in brush; the paper comes up over its foot with the group's name, the
  /// seven days and the day's people. Nobody stands in the painting, so nothing in it can be read as an order.
  Widget _heroPage(BuildContext context, FrHeroLook look, BoxConstraints box, Widget swipe, Widget? tipW, {required String sub, required bool litNow, required Color litC, required bool created}) {
    final zh = Lang.of(context), mq = MediaQuery.of(context), width = box.maxWidth, k = width / TermArt.w, b = v.wk.b[v.wk.day];
    String l(String en, String z) => zh ? z : en;
    // on a short phone the paper comes further up, as far as the foot of the Moon or the Sun, so the people are not pushed
    // off the screen
    final full = FrHero.sheetTop * k, least = (TermArt.disc.dy + TermArt.r - 20) * k;
    final sheetTop = (box.minHeight > 0 ? math.max(least, math.min(full, box.minHeight - 430)) : full).roundToDouble(), day = termOfDay(f.today());
    v.sign = day.term.k; // the page is drawn again when the term turns (Friends.tick)
    final ink = look.ink;
    final top = FrHeroTop(
      day: day,
      look: look,
      height: sheetTop + FrHero.radius + 8,
      top: mq.padding.top,
      lit: litNow,
      litIn: _litIn,
      onTerms: widget.frozen != null ? null : () => frTermsSheet(context, day),
      leading: widget.onBack == null
          ? null
          : FrHeroPill(
              key: const ValueKey('frBack'),
              look: look,
              semantics: l('Friends', dz('朋友')),
              onTap: widget.onBack!,
              child: Padding(padding: const EdgeInsets.only(right: 2), child: SizedBox(width: 10, height: 17, child: CustomPaint(painter: _BackChev(look.pillInk)))),
            ),
      actions: [
        if (!created) FrHeroPill(key: const ValueKey('frInvite'), look: look, label: l('Invite', '邀请'), onTap: () => frInviteSheet(context, widget.s, v.id, v.name)),
        FrHeroPill(
          key: const ValueKey('frMore'),
          look: look,
          semantics: l('Group settings', '小组设置'),
          onTap: () {
            if (f.tipOn) _tipAway();
            frSettingsSheet(context, widget.s);
          },
          child: CustomPaint(size: const Size.square(20), painter: _Dots(look.pillInk)),
        ),
      ],
    );
    final name = Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(v.name, key: const ValueKey('frName'), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 30, height: 1.2, fontWeight: FontWeight.w700, color: ink)),
        const SizedBox(height: 4),
        if (litNow)
          Text.rich(
            TextSpan(text: '${frSummary(b!, frDayLong(v.wk, v.wk.day, zh), zh)} · ', children: [TextSpan(text: frLitText(zh, cn: isChina), style: TextStyle(color: litC, fontWeight: FontWeight.w600))]),
            key: const ValueKey('frSub'),
            semanticsLabel: sub,
            style: TextStyle(fontSize: 14, height: 1.3, color: ink.withValues(alpha: .64)),
          )
        else
          Text(sub, key: const ValueKey('frSub'), style: TextStyle(fontSize: 14, height: 1.3, color: ink.withValues(alpha: .64))),
      ]),
    );
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _down,
      child: Stack(key: _stackKey, clipBehavior: Clip.none, children: [
        Positioned(left: 0, right: 0, top: 0, child: top),
        // where the tip under the three dots hangs: just under the row of glass buttons
        Positioned(left: 0, top: 0, width: 1, height: mq.padding.top + 68, child: SizedBox(key: _headKey)),
        Padding(
          padding: EdgeInsets.only(top: sheetTop),
          child: FrHeroSheet(
            look: look,
            minHeight: math.max(0, box.minHeight - sheetTop),
            child: Padding(
              padding: EdgeInsets.only(top: 24, bottom: widget.foot),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [name, swipe]),
            ),
          ),
        ),
        ?tipW,
      ]),
    );
  }

  /// The day's people on the paper: the same rows, with no card round them, and the cheers fly to the faces.
  Widget _heroDay(BuildContext context, int day) {
    final pal = Palette.of(context), zh = Lang.of(context), w = v.wk, b = w.b[day]!;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (w.err.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
          child: Text(frErrorText(w.err, zh), style: TextStyle(fontSize: 13, height: 1.35, fontWeight: FontWeight.w500, color: pal.label2)),
        ),
      FrHeroRows(
        key: const ValueKey('frRows'),
        fx: day == w.day ? f.fx : null,
        glints: day == 6 && w.day == 6 ? f.cheerGlints() : const {},
        line: pal.separator,
        rows: [for (final x in b) (x['user_id'] as String? ?? '', _PersonRow(s: widget.s, x: x, day: day, bump: true))],
      ),
      const SizedBox(height: 12),
    ]);
  }

  /// A person's child seats under their row (Ramadan, today only): your own open their sheet, and show unmarked ones too.
  List<Widget> _kidRows(BuildContext context, FrRow x) {
    final s = widget.s, now = Friends.clock();
    if (x['is_me'] == true) {
      return [
        for (final k in s.ramKids) KidRow(key: ValueKey('frKid-${k['id']}'), name: k['n'] ?? '', word: s.ramKidWord(k, now), lit: frLit(x) && s.ramKidWord(k, now) != 'none', onTap: () => ramKidSheet(context, s, id: k['id'])),
      ];
    }
    return [for (final k in frKids(x)) KidRow(name: k.name, word: k.word, lit: frLit(x) && k.word != 'none')];
  }

  /// One day of the group: the sky, the star you tapped, the summary and the people.
  Widget _body(BuildContext context, int day) {
    final pal = Palette.of(context), zh = Lang.of(context), w = v.wk, b = w.b[day];
    final ram = !isChina && widget.s.ramMode(Friends.clock());
    String l(String en, String z) => zh ? z : en;
    if (b != null && b.length == 1 && day == w.day) {
      // under the painting the invitation is the page: no second sky
      if (widget.look != null) return _InviteInline(s: widget.s, v: v);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_sky(context, b, true), _InviteInline(s: widget.s, v: v)]);
    }
    if (b != null && widget.look != null) return _heroDay(context, day);
    if (b != null) {
      final sel = b.where((r) => r['user_id'] == v.sel).firstOrNull;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _sky(context, b, false),
        // Ramadan, the two hours before dawn (0.200.0): wake the group for suhoor
        if (ram && day == w.day && widget.s.friends.signedIn)
          if (ramWakeWindow(widget.s, Friends.clock()) case final ww?) WakeTable(key: ValueKey('wake-${v.id}-${ww.night}'), s: widget.s, gid: v.id, night: ww.night),
        if (sel != null) _SelCard(s: widget.s, x: sel),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Text(isChina && widget.s.springLook(Friends.clock()) ? frSpringSummary(b, frDayLong(w, day, zh), today: day == 6) : frSummary(b, frDayLong(w, day, zh), zh, ram: ram && day == w.day), key: const ValueKey('frSum'), style: TextStyle(fontSize: 13, height: 1.35, fontWeight: FontWeight.w500, color: pal.label2, letterSpacing: -.1)),
        ),
        if (w.err.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Text(frErrorText(w.err, zh), style: TextStyle(fontSize: 13, height: 1.35, fontWeight: FontWeight.w500, color: pal.label2)),
          ),
        Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            for (var i = 0; i < b.length; i++) ...[
              if (i > 0) Padding(padding: const EdgeInsets.only(left: 16), child: Container(height: .5, color: pal.separator)),
              _PersonRow(s: widget.s, x: b[i], day: day),
              if (ram && day == w.day) ..._kidRows(context, b[i]),
            ],
          ]),
        ),
        if (ram && day == w.day && widget.s.ramKids.length < RamKids.max)
          Btn(l('Add a child', '添加孩子'), key: const ValueKey('frAddKid'), quiet: true, onTap: () => ramKidSheet(context, widget.s)),
      ]);
    }
    if (w.err.isNotEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 28, 16, 28),
          child: Text(frErrorText(w.err, zh), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, color: pal.label2)),
        ),
        Btn(l('Try again', '重试'), key: const ValueKey('frRetry'), sec: true, onTap: () {
          w.err = '';
          setState(() {});
          f.loadBoard(true);
        }),
      ]);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 28),
      child: Text(l('Loading…', '加载中…'), key: const ValueKey('frWait'), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, color: pal.label2)),
    );
  }

  /// Ramadan's family table (0.190.0): the same board as a night of lanterns, one per person and one small one per child
  /// seat marked today, lit at that person's own iftar; empty strings are seats to invite to.
  Widget _lanterns(BuildContext context, List<FrRow> rows, bool created) {
    final zh = Lang.of(context), now = Friends.clock(), s = widget.s;
    v.sign = 'ramadan'; // never a sign's key, so the board redraws each minute and lamps light on time
    final people = f.ordered(rows, v).take(lanternSlots.length).toList();
    final kids = <SkyKid>[];
    // a child hangs on the free place nearest below its parent: on the parent's own string when it is free
    final free = [for (var j = people.length; j < lanternSlots.length; j++) j];
    for (final (j, x) in people.indexed) {
      final mine = x['is_me'] == true;
      final ks = mine ? [for (final k in s.ramKids) if (s.ramKidWord(k, now).isNotEmpty) (name: k['n']!, word: s.ramKidWord(k, now))] : frKids(x);
      for (final k in ks) {
        if (free.isEmpty) break;
        final p = lanternSlots[j];
        num d(int f) => (lanternSlots[f][0] - p[0]).abs() * 2 + (lanternSlots[f][1] - p[1] - 110).abs();
        final f = free.reduce((a, b) => d(b) < d(a) ? b : a);
        free.remove(f);
        kids.add(SkyKid(name: k.name, word: k.word, at: lanternSlots[f], from: p, lit: frLit(x) && k.word != 'none'));
      }
    }
    final cap = ramTableCaption(s, now, zh);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Center(
        child: FrSky(
          key: const ValueKey('frSky'),
          h: created ? 360 : 400,
          lantern: true,
          stars: [for (var j = 0; j < people.length; j++) _star(people[j], lanternSlots[j])],
          kids: kids,
          seats: people.length >= frMaxMembers ? const [] : [for (final f in free) lanternSlots[f]],
          title: cap.title,
          sub: cap.sub,
          sel: v.sel,
          t0: widget.t0,
          onStar: (u) {
            Haptics.play('select');
            setState(() => v.sel = v.sel == u ? null : u);
          },
          onSeat: () => frInviteSheet(context, widget.s, v.id, v.name),
          glints: v.wk.day == 6 ? f.cheerGlints() : const {},
          fx: f.fx,
        ),
      ),
    );
  }

  /// 轻伴's 「节后轻断季」: the group's sky is a night of red 花灯, one per person (friends_spring.dart).
  Widget _springSky(BuildContext context, List<FrRow> rows, bool created, int day, int days) {
    final cn = CnSky.of(termOfDay(f.today()));
    v.sign = 'spring-${cn.term.k}';
    final people = f.ordered(rows, v).take(springSlots.length).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Center(
        child: FrSky(
          key: const ValueKey('frSky'),
          h: created ? 330 : 352,
          spring: SpringSky(day, days, cn),
          onSign: () => frTermsSheet(context, cn.day),
          stars: [for (var j = 0; j < people.length; j++) _star(people[j], springSlots[j], lamp: frSpringLit(people[j], today: v.wk.day == 6))],
          seats: people.length >= frMaxMembers ? const [] : [for (var j = people.length; j < math.min(people.length + 2, springSlots.length); j++) springSlots[j]],
          title: '',
          sub: '',
          sel: v.sel,
          t0: widget.t0,
          onStar: (u) {
            Haptics.play('select');
            setState(() => v.sel = v.sel == u ? null : u);
          },
          onSeat: () => frInviteSheet(context, widget.s, v.id, v.name),
          glints: v.wk.day == 6 ? f.cheerGlints() : const {},
          fx: f.fx,
        ),
      ),
    );
  }

  Widget _sky(BuildContext context, List<FrRow> rows, bool created) {
    if (!isChina && widget.s.ramMode(Friends.clock())) return _lanterns(context, rows, created);
    final now = Friends.clock();
    if (isChina && widget.s.springLook(now)) return _springSky(context, rows, created, widget.s.springDay(now)!, widget.s.springSeason(now)!.days);
    final zh = Lang.of(context), sg = signAt(f.today()), lay = signLayout(sg, created ? 24 : 0);
    // 轻伴: the solar term's paper sky in place of the star sign (Tengbo, 6 Dec 2026)
    final cn = isChina ? CnSky.of(termOfDay(f.today()), created ? 24 : 0) : null;
    v.sign = cn?.term.k ?? sg.k;
    final people = f.ordered(rows, v), pts = cn?.slots ?? lay.slots, nn = math.min(people.length, pts.length);
    // fasting together (0.260.0): today's sky of a group of two or more carries the ask, or the line to make one; an ask
    // whose start time is two hours gone leaves with nothing in its place (one ask per group and day)
    final together = frTogetherOn && !created && widget.frozen == null && identical(rows, v.wk.b[6]) && f.signedIn && !v.askOff && (v.ask == null || frAskLive(v.ask, now));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Center(
        child: FrSky(
          key: const ValueKey('frSky'),
          h: created ? 360 : 400,
          up: created ? 24 : 0,
          stars: [for (var i = 0; i < nn; i++) _star(people[i], pts[i])],
          seats: pts.sublist(nn, math.max(nn, frMaxMembers)),
          art: cn == null && lay.fig ? lay.art : null,
          artByHeight: created,
          cn: cn,
          title: signName(sg, zh),
          sub: signCaption(sg, zh),
          sel: v.sel,
          t0: widget.t0,
          look: v.look,
          onLook: (x) => setState(() => v.look = x),
          onSign: () => cn != null ? frTermsSheet(context, cn.day) : frSkiesSheet(context, [for (final x in people.take(10)) _star(x, const [0, 0])], sg),
          onStar: (u) {
            Haptics.play('select');
            setState(() => v.sel = v.sel == u ? null : u);
          },
          onSeat: () => frInviteSheet(context, widget.s, v.id, v.name),
          glints: v.wk.day == 6 ? f.cheerGlints() : const {},
          fx: f.fx,
          lit: !created && frSkyLit(rows),
          litIn: identical(rows, v.wk.b[6]) ? _litIn : null,
          head: together ? TogetherPill(s: widget.s, v: v) : null,
          headH: together ? TogetherPill.height(v.ask) : 0,
        ),
      ),
    );
  }
}

/// The ease of the tip's arrival (the app's --spring: a little overshoot, then still).
class _TipSpring extends Curve {
  const _TipSpring();
  @override
  double transformInternal(double t) => 1 - math.pow(2, -9 * t) * math.cos(t * math.pi * 1.6) * (1 - t * .1);
}

class _Tip extends StatelessWidget {
  final VoidCallback onClose;
  const _Tip({super.key, required this.onClose});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context);
    final bg = pal.dark ? const Color(0xFF2C2C2E) : pal.card;
    return Stack(clipBehavior: Clip.none, children: [
      Positioned(right: 15, top: -7, child: Transform.rotate(angle: math.pi / 4, child: Container(width: 14, height: 14, decoration: BoxDecoration(color: bg, borderRadius: const BorderRadius.only(topLeft: Radius.circular(3)))))),
      Container(
        key: const ValueKey('frTip'),
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          boxShadow: pal.dark
              ? const [BoxShadow(color: Color(0x80000000), blurRadius: 30, offset: Offset(0, 10))]
              : const [BoxShadow(color: Color(0x24000000), blurRadius: 30, offset: Offset(0, 10)), BoxShadow(color: Color(0x14000000), blurRadius: 3, offset: Offset(0, 1))],
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(zh ? '更多小组' : 'More groups', style: TextStyle(fontSize: 15, height: 1.3, fontWeight: FontWeight.w600, color: pal.label, letterSpacing: -.2)),
              const SizedBox(height: 2),
              Text(zh ? '在这里新建或加入其他小组。' : 'Start or join another group from here.', style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2, letterSpacing: -.1)),
            ]),
          ),
          const SizedBox(width: 4),
          Semantics(
            button: true,
            label: zh ? '关闭' : 'Close',
            child: GestureDetector(
              key: const ValueKey('frTipX'),
              behavior: HitTestBehavior.opaque,
              onTap: onClose,
              child: Transform.translate(
                offset: const Offset(0, -12),
                child: SizedBox(width: 44, height: 44, child: Center(child: LineIcon(LineIcon.close, size: 16, stroke: 2.2 * 24 / 16 * .67, color: pal.label2))),
              ),
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _Dots extends CustomPainter {
  final Color c;
  _Dots(this.c);
  @override
  void paint(Canvas canvas, Size s) {
    final k = s.width / 24, p = Paint()..color = c;
    for (final x in [5.0, 12.0, 19.0]) {
      canvas.drawCircle(Offset(x * k, 12 * k), 2 * k, p);
    }
  }

  @override
  bool shouldRepaint(_Dots o) => o.c != c;
}

class _BackChev extends CustomPainter {
  final Color c;
  _BackChev(this.c);
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawPath(
      Path()
        ..moveTo(8.5, 1.5)
        ..lineTo(1.5, 8.5)
        ..lineTo(8.5, 15.5),
      Paint()
        ..color = c
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_BackChev o) => o.c != c;
}

/// Invite and ••• at the top of a group: 44 pt, fully round, grey fill.
class _Pill extends StatelessWidget {
  final String? label, semantics;
  final Widget? child;
  final VoidCallback onTap;
  const _Pill({super.key, this.label, this.semantics, this.child, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    return Semantics(
      button: true,
      label: semantics ?? label,
      excludeSemantics: true,
      child: Pressable(
        scale: .97,
        haptic: 'light',
        onTap: onTap,
        child: Container(
          height: 44,
          width: child != null ? 44 : null,
          padding: EdgeInsets.symmetric(horizontal: child != null ? 0 : 18),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(999)),
          child: child ?? Text(label!, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: pal.label, letterSpacing: -.2)),
        ),
      ),
    );
  }
}

class _DayBtn extends StatelessWidget {
  final String dow, label;
  final int n;
  final bool on;

  /// The colour of the small dot under a day whose sky was lit, or null.
  final Color? lit;
  final VoidCallback onTap;
  const _DayBtn({super.key, required this.dow, required this.n, required this.on, required this.label, required this.onTap, this.lit});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), ink = on ? pal.onTint : pal.label;
    return Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          height: 56,
          decoration: BoxDecoration(color: on ? pal.tint : pal.tint.withValues(alpha: 0), borderRadius: BorderRadius.circular(16)),
          child: Stack(alignment: Alignment.center, children: [
            Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(dow, style: TextStyle(fontSize: 11, height: 1, fontWeight: FontWeight.w500, color: on ? ink.withValues(alpha: .72) : pal.label2)),
              const SizedBox(height: 3),
              Text('$n', style: TextStyle(fontSize: 17, height: 1, fontWeight: FontWeight.w600, color: ink, fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
            if (lit != null) Positioned(bottom: 5, child: Container(key: const ValueKey('frLitDot'), width: 4, height: 4, decoration: BoxDecoration(color: on ? ink.withValues(alpha: .8) : lit, shape: BoxShape.circle))),
          ]),
        ),
      ),
    );
  }
}

/// A coloured rounded square with a line icon (the web app's .mi), for Friends' rows.
class FrMi extends StatelessWidget {
  final String d, tone;
  const FrMi(this.d, this.tone, {super.key});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), dark = pal.dark;
    final (bg, fg) = switch (tone) {
      'gold' => dark ? (const Color(0x38FFD60A), const Color(0xFFFFD60A)) : (const Color(0xFFFFE48A), const Color(0xFF4A3A00)),
      'red' => (pal.red.withValues(alpha: .12), pal.red),
      _ => (pal.fill2, pal.label2),
    };
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(9)),
      child: LineIcon(d, size: 18, stroke: 1.9, color: fg),
    );
  }
}

/// A person's name with "You" after it, and their status under it.
class FrName extends StatelessWidget {
  final FrRow x;
  final String sub;
  final double size, subSize;

  /// Who cheered you today ("✦ from Maya"), in gold after the status (0.144.0).
  final String? from;
  const FrName({super.key, required this.x, required this.sub, this.size = 16, this.subSize = 13, this.from});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text.rich(
        TextSpan(children: [
          TextSpan(text: x['display_name'] as String? ?? '', style: TextStyle(fontSize: size, height: 1.25, fontWeight: FontWeight.w500, color: pal.label, letterSpacing: -.2)),
          if (x['is_me'] == true) TextSpan(text: '  ${zh ? '我' : 'You'}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w400, color: pal.label2, letterSpacing: -.1)),
          // days in a row: a gold spark and the count after the name ("A · Number by the name", Tengbo 2 Dec 2026)
          if (frStreak(x) > 0) WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: const EdgeInsets.only(left: 7), child: StreakMark(frStreak(x), key: const ValueKey('frStreak')))),
        ]),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      if (sub.isNotEmpty)
        Text(
          sub,
          style: TextStyle(fontSize: subSize, height: 1.3, color: pal.label2, letterSpacing: -.1),
        ),
      // on its own line, so a long list of names never breaks the status (中文 wrapped mid-word after it)
      if (from != null)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            from!,
            key: const ValueKey('frCheeredBy'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: subSize, height: 1.3, fontWeight: FontWeight.w600, color: pal.dark ? const Color(0xFFFFD45E) : const Color(0xFF9A6200), letterSpacing: -.1),
          ),
        ),
    ]);
  }
}

/// One person on the day (the web app's .fr-row): picture, name, status, Cheer (today, someone fasting), and their disc.
class _PersonRow extends StatelessWidget {
  final Store s;
  final FrRow x;
  final int day;

  /// The face bounces when a cheer lands on it (the page under the painting, where the faces are the only stars).
  final bool bump;
  const _PersonRow({required this.s, required this.x, required this.day, this.bump = false});
  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), f = s.friends, uid = x['user_id'] as String? ?? '';
    // Ramadan's family table (0.190.0): one word each, your own iftar time on your own row, and a lantern for the disc
    final ram = !isChina && s.ramMode(Friends.clock()) && day == 6;
    var sub = ram ? (x['is_me'] == true ? ramMyWord(s, x, Friends.clock(), zh) : frRamWord(x, zh)) : frRowText(x, zh);
    final cr = (x['cheers_received'] as num?)?.toInt() ?? 0;
    // your own row names who cheered you today (0.144.0); an older database only says how many
    final who = x['is_me'] == true && day == 6 ? f.cheerersOfMe() : null;
    String? from;
    if (who != null && who.isNotEmpty) {
      from = frCheeredBy(who, zh);
    } else if (x['is_me'] == true && day == 6 && f.pattersOfMe().isNotEmpty) {
      from = frPattedBy(f.pattersOfMe(), zh);
    } else if (who == null && x['is_me'] == true && cr > 0) {
      sub += ' · ${zh ? '$cr 次加油' : '$cr ${cr == 1 ? 'cheer' : 'cheers'}'}';
    }
    final done = x['cheered_by_me'] == true, back = !done && f.cheeredMe(uid);
    final d = frDisc(x);
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Row(children: [
        Expanded(
          child: Semantics(
            button: true,
            label: '${x['display_name']}, ${frSaid(x, zh)}',
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('frRow-$uid'),
              behavior: HitTestBehavior.opaque,
              onTap: () => frWhoSheet(context, s, uid),
              child: Container(
                constraints: const BoxConstraints(minHeight: 68),
                padding: const EdgeInsets.fromLTRB(16, 10, 0, 10),
                child: Row(children: [
                  if (bump)
                    CheerBump(fx: f.fx, uid: uid, child: Crowned(on: !ram && frCrown(x), size: 38, child: SkyAvatar(x['avatar'] as String?, uid: uid, size: 38)))
                  else
                    Crowned(on: !ram && frCrown(x), size: 38, child: SkyAvatar(x['avatar'] as String?, uid: uid, size: 38)),
                  const SizedBox(width: 12),
                  Expanded(child: FrName(x: x, sub: sub, from: from)),
                ]),
              ),
            ),
          ),
        ),
        if (f.cheerable(x)) ...[
          const SizedBox(width: 8),
          Semantics(
            button: true,
            selected: done,
            label: done ? (zh ? '已给${x['display_name']}加油' : 'Cheered ${x['display_name']}') : frCheerSaid(x['display_name'] as String? ?? '', back, zh),
            excludeSemantics: true,
            child: CheerButton(
              key: ValueKey('frCheer-$uid'),
              label: done ? (zh ? '已加油' : 'Cheered') : frCheerWord(back, zh),
              done: done,
              onCheer: (at) => frCheer(context, s, x, from: at),
            ),
          ),
        ],
        // 拍一拍 (0.262.0): a friend who has not fasted for three days; one tap, once a week, an invitation and never a reproach
        if (!ram && (f.pattable(x) || f.patted(x))) ...[
          const SizedBox(width: 8),
          Semantics(
            button: true,
            selected: f.patted(x),
            label: f.patted(x) ? (zh ? '已拍了拍${x['display_name']}' : 'Poked ${x['display_name']}') : (zh ? '拍一拍${x['display_name']}，邀请一起断食' : 'Poke ${x['display_name']} to fast together'),
            excludeSemantics: true,
            child: CheerButton(
              key: ValueKey('frPat-$uid'),
              label: f.patted(x) ? (zh ? '已拍' : 'Poked') : (zh ? '拍一拍' : 'Poke'),
              done: f.patted(x),
              onCheer: (at) => frPat(context, s, x),
            ),
          ),
        ],
        const SizedBox(width: 8),
        if (ram) RowLamp(key: ValueKey('frRowLamp-$uid'), row: x) else FrDiscView(kind: d.kind, fill: d.fill, size: 32),
      ]),
    );
  }
}

/// The star you tapped: name, status and Cheer (the rest of their week is one tap on the name).
class _SelCard extends StatelessWidget {
  final Store s;
  final FrRow x;
  const _SelCard({required this.s, required this.x});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context), uid = x['user_id'] as String? ?? '', done = x['cheered_by_me'] == true;
    final back = !done && s.friends.cheeredMe(uid);
    // Ramadan's family table (0.190.0): the one word, and no crown (nothing in Ramadan is a score)
    final ram = !isChina && s.ramMode(Friends.clock()) && s.friends.view?.wk.day == 6;
    return Container(
      key: const ValueKey('frSel'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      constraints: const BoxConstraints(minHeight: 68),
      padding: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(22)),
      child: Row(children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => frWhoSheet(context, s, uid),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 0, 10),
              child: Row(children: [
                Crowned(on: !ram && frCrown(x), size: 40, child: SkyAvatar(x['avatar'] as String?, uid: uid, size: 40)),
                const SizedBox(width: 12),
                Expanded(child: FrName(x: x, sub: ram ? frRamWord(x, zh) : frRowText(x, zh), size: 17)),
              ]),
            ),
          ),
        ),
        if (s.friends.cheerable(x)) ...[
          const SizedBox(width: 8),
          Semantics(
            button: true,
            selected: done,
            excludeSemantics: true,
            label: done ? (zh ? '已加油' : 'Cheered') : frCheerSaid(x['display_name'] as String? ?? '', back, zh),
            child: CheerButton(
              key: const ValueKey('frSelCheer'),
              big: true,
              label: done ? (zh ? '已加油' : 'Cheered') : frCheerWord(back, zh),
              done: done,
              onCheer: (at) => frCheer(context, s, x, from: at),
            ),
          ),
        ],
      ]),
    );
  }
}

/// A group that is just you: the invite is right on the page, its QR code on the left and the code on the right (Tengbo
/// picked B, 6 Dec 2026), so a friend beside you can scan it without another tap.
class _InviteInline extends StatelessWidget {
  final Store s;
  final FrView v;
  const _InviteInline({required this.s, required this.v});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context), inv = v.inv;
    String l(String en, String z) => zh ? z : en;
    final label = Text(l('Invite code', '邀请码'), textAlign: inv == null ? TextAlign.center : TextAlign.left, style: TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w500, color: pal.label2));
    Widget code(double fs, TextAlign a) => Text(inv == null ? '…' : formatCode(inv['code'] as String?), key: const ValueKey('frInvCode'), textAlign: a, style: TextStyle(fontSize: fs, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: fs * .14, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]));
    final List<Widget> kids;
    if (inv == null) {
      kids = [label, Padding(padding: const EdgeInsets.only(top: 2), child: code(30, TextAlign.center))];
    } else {
      final link = joinLink(frJoinBase, inv['code'] as String? ?? '');
      kids = [
        Row(children: [
          Semantics(
            image: true,
            label: l('QR code for the invite', '邀请二维码'),
            child: Container(
              key: const ValueKey('frInvQr'),
              width: 124,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: const Color(0xFFFFFFFF), borderRadius: BorderRadius.circular(12), border: Border.all(color: pal.separator)),
              child: AspectRatio(aspectRatio: 1, child: CustomPaint(painter: QrPainter(qrMatrix(link)))),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              label,
              const SizedBox(height: 2),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: code(26, TextAlign.left)),
              const SizedBox(height: 6),
              Text(l('Friends can scan it to join.', dz('朋友扫一扫就能加入。')), style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        InviteButtons(s: s, link: link, name: v.name, code: inv['code'] as String? ?? '', pad: false),
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 4),
          // the web app's .note outside a sheet: the page's own 17 pt text
          child: Text(l('Valid for 7 days. Share it only with people you know.', '7 天内有效，请只发给你认识的人。'), textAlign: TextAlign.center, style: TextStyle(fontSize: 17, height: 1.47, letterSpacing: -.37, color: pal.label)),
        ),
      ];
    }
    return Container(
      key: const ValueKey('frInv2'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: kids),
    );
  }
}

