// Friends' sheets, built like the web app's (js/friends-ui.js): Sign in, your name in groups with its sky picture, a new
// group, the invite (QR code, code, WhatsApp/Messages or 微信, Copy, More), an invite code typed in, what joining shares, one person's week,
// the group's settings (roster, Share my status, Rename, Leave) and the careful confirmations. Scan QR code reads a
// friend's invite with the camera.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/avatar.dart';
import '../core/edition.dart';
import '../core/friends.dart';
import '../core/qr.dart';
import '../core/zodiac.dart';
import '../native/haptics.dart';
import '../state/friends.dart';
import '../state/ram.dart';
import '../state/store.dart';
import '../ui/avatars.dart';
import '../ui/crown.dart';
import '../ui/icons.dart';
import '../ui/ph.dart';
import '../ui/l10n.dart';
import '../ui/share_glyphs.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import '../ui/toast.dart';
import 'account.dart';
import 'friends.dart';
import 'friends_cheer.dart';
import 'friends_hero.dart';
import 'friends_sky.dart';
import 'me.dart' show GoogleG, Chev;
import 'me_sheets.dart' show ctrHead;
import 'phone_sign_in.dart';
import '../state/stats.dart';

const _personD = 'M12 12a4 4 0 1 0 0-8a4 4 0 0 0 0 8ZM5 20a7 7 0 0 1 14 0';
const _plusD = 'M12 5v14M5 12h14', _penD = 'M4 20h4L19 9l-4-4L4 16zM13 7l4 4', _flagD = 'M5 21V4M5 4h11l-2 4 2 4H5';
const _exitD = 'M14 4h4a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-4M10 8l-4 4 4 4M6 12h10';
const _linkD = 'M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1M14 10a4 4 0 0 0-5.7 0l-3 3A4 4 0 0 0 11 18.7l1-1';

/// Tests swap these for fakes.
class FrShare {
  static Future<void> Function(String text) share = (t) async {
    await SharePlus.instance.share(ShareParams(text: t, title: 'Bluemoon 轻伴'));
  };

  /// Opens another app with the invite in it (WhatsApp, Messages, WeChat); false when no app on the phone takes it.
  static Future<bool> Function(Uri uri) open = (u) async {
    try {
      return await launchUrl(u, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  };

  /// 轻伴's 保存二维码: a picture into Photos (add-only access, which gal asks for the first time).
  static Future<void> Function(Uint8List png) savePhoto = (b) => Gal.putImageBytes(b, name: 'qingban-invite');

  /// The phone's region (US, CA, NO...), which decides whether Messages or WhatsApp comes first.
  static String? Function() region = () => ui.PlatformDispatcher.instance.locale.countryCode;
}

/// The camera view of Scan QR code: it reports each QR code it reads ([onText]) and whether the camera couldn't start
/// ([onError], with true when camera access is off). Tests swap it for a fake, as there is no camera there.
typedef FrCamera = Widget Function({required void Function(String text) onText, required void Function(bool denied) onError});

class FrScan {
  static FrCamera camera = _PhoneCamera.new;
}

NavigatorState _nav(BuildContext c) => Navigator.of(c, rootNavigator: true);

/// Closes this sheet and opens the next in its place.
void _swap(BuildContext c, void Function(BuildContext root) open) {
  final nav = _nav(c);
  nav.pop();
  open(nav.context);
}

/// Closes this sheet and says why in a toast.
void _gone(NavigatorState nav, String msg) {
  nav.pop();
  Toast.show(nav.context, msg);
}

String _errText(BuildContext c, Object e) => frErrorText(frErrorKey(e), Lang.of(c));

void _fail(BuildContext c, Object e) {
  if (c.mounted) Toast.show(c, frErrorText(frErrorKey(e), Lang.of(c)));
}

String _l(BuildContext c, String en, String zh) => Lang.of(c) ? zh : en;

/// A text field in a group row, like the web app's .field (label on the left, the box on the right).
class _Field extends StatelessWidget {
  final String label;
  final TextEditingController ctl;
  final int max;
  final String? hint;
  final bool code, words;
  final String k;
  final VoidCallback onDone;
  const _Field({required this.label, required this.ctl, required this.max, this.hint, this.code = false, this.words = false, required this.k, required this.onDone});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    return Group(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 17, color: pal.label))),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: CupertinoTextField(
              key: ValueKey(k),
              controller: ctl,
              autofocus: ctl.text.isEmpty,
              maxLength: max,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: code ? TextCapitalization.characters : words ? TextCapitalization.words : TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => onDone(),
              textAlign: TextAlign.right,
              placeholder: hint,
              placeholderStyle: TextStyle(fontSize: 17, color: pal.label3, letterSpacing: code ? 1.4 : null),
              style: TextStyle(fontSize: 17, color: pal.label, letterSpacing: code ? 1.4 : null),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ]),
      ),
    ]);
  }
}

/// A row in a sheet's group: a coloured tile, the label, and a chevron when it opens something.
class _Row extends StatelessWidget {
  final String k, d, tone, label;
  final String? value; // grey, before the chevron
  final bool chev, red;
  final VoidCallback onTap;
  const _Row(this.k, this.d, this.tone, this.label, {this.value, this.chev = true, this.red = false, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    return Pressable(
      key: ValueKey(k),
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
          Expanded(child: Text(label, style: TextStyle(fontSize: 17, color: red ? pal.red : pal.label))),
          if (value != null && value!.isNotEmpty) ...[
            const SizedBox(width: 8),
            // a capped width, not Flexible: a loose Flexible splits the free space with the label and leaves a gap before the chevron
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 150), child: Text(value!, key: ValueKey('$k-v'), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right, style: TextStyle(fontSize: 17, color: pal.label2))),
            const SizedBox(width: 6),
          ],
          if (chev) const Chev(),
        ]),
      ),
    );
  }
}

// ---------- Sign in ----------
const _saveLede = ('Your fasts are backed up and come with you to a new phone. Everything works without an account too.', '断食记录会备份，换手机也带得走。不登录，一切照常能用。');

/// Apple, Google or email. From Friends it says only Friends needs an account; from the welcome screen ([back]) it says
/// the backup comes back (0.145.0); from the offer after a fast ([save], 0.176.0) that the fasts are backed up.
/// The China edition signs in with a phone number instead (lib/screens/phone_sign_in.dart).
void frSignInSheet(BuildContext context, Store s, {bool back = false, bool save = false}) => isChina
    ? phoneSignInSheet(
        context,
        s,
        lede: back ? ('Your fasts and settings come back from your backup.', '你的断食记录和设置会从备份中恢复。') : save ? _saveLede : ('Only Friends needs an account.', dz('只有朋友功能需要账号。')),
      )
    : showSheet(context, (c) {
  final pal = Palette.of(c);
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    SheetHead(
      _l(c, 'Sign in', '登录'),
      lede: back ? _l(c, 'Your fasts and settings come back from your backup.', '你的断食记录和设置会从备份中恢复。') : save ? _l(c, _saveLede.$1, _saveLede.$2) : _l(c, 'Only Friends needs an account.', dz('只有朋友功能需要账号。')),
    ),
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (appleHere) ...[
          SignInButton(
            key: const ValueKey('frApple'),
            label: _l(c, 'Continue with Apple', '通过 Apple 继续'),
            bg: pal.dark ? const Color(0xFFFFFFFF) : const Color(0xFF000000),
            fg: pal.dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
            icon: AppleLogo(color: pal.dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF)),
            onTap: () {
              _nav(c).pop();
              appleSignIn(context, s);
            },
          ),
          const SizedBox(height: 10),
        ],
        SignInButton(
          key: const ValueKey('frGoogle'),
          label: _l(c, 'Continue with Google', '用 Google 继续'),
          bg: pal.dark ? const Color(0xFF131314) : const Color(0xFFFFFFFF),
          fg: pal.dark ? const Color(0xFFE3E3E3) : const Color(0xFF1F1F1F),
          border: pal.dark ? const Color(0xFF8E918F) : const Color(0xFF747775),
          icon: const SizedBox(width: 20, height: 20, child: CustomPaint(painter: GoogleG())),
          onTap: () {
            _nav(c).pop();
            googleSignIn(context, s);
          },
        ),
        const SizedBox(height: 10),
        SignInButton(
          key: const ValueKey('frEmail'),
          label: _l(c, 'Continue with email', '用邮箱继续'),
          bg: pal.fill,
          fg: pal.label,
          weight: FontWeight.w500,
          onTap: () => _swap(c, (r) => emailSheet(r, s)),
        ),
      ]),
    ),
  ]);
});

// ---------- your name in groups ----------
/// The name friends see (never taken from the email address) and the sky picture. [next] runs once it is saved.
void frNameSheet(BuildContext context, Store s, {void Function(BuildContext root)? next}) => frSheet(context, (c) => _Name(s: s, next: next));

class _Name extends StatefulWidget {
  final Store s;
  final void Function(BuildContext root)? next;
  const _Name({required this.s, this.next});
  @override
  State<_Name> createState() => _NameState();
}

class _NameState extends State<_Name> {
  Friends get f => widget.s.friends;
  late final _in = TextEditingController(text: (f.profile?['display_name'] as String?) ?? widget.s.name ?? '');
  late String av = () {
    final a = (f.profile?['avatar'] as String?) ?? defaultIcon(widget.s.cloud.auth?.uid ?? '');
    return avatarNowId(a) ?? avatarIds.first.$1;
  }();
  bool busy = false;

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final n = cleanName(_in.text);
    if (!validName(n)) return Toast.show(context, _l(context, 'Add a name first.', '先起个名字。'));
    if (busy) return;
    setState(() => busy = true);
    try {
      await f.saveProfile(n, av);
      if (widget.next == null) f.loadBoard(true); // changed from a group's settings: the group shows the new name
      if (!mounted) return;
      final next = widget.next;
      if (next != null) {
        _swap(context, next);
      } else {
        _nav(context).pop();
      }
    } catch (e) {
      if (mounted) setState(() => busy = false);
      if (mounted) _fail(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(_l(context, 'Your name in groups', '你在小组里的名字')),
      const SizedBox(height: 10),
      _Field(label: _l(context, 'Name', '名字'), ctl: _in, max: frNameMax, words: true, k: 'frNameIn', onDone: _go),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Semantics(
          label: _l(context, 'Sky picture', '天空头像'),
          container: true,
          child: AvatarGrid(
            tile: (a, size) => Semantics(
              button: true,
              selected: a.id == av,
              label: zh ? a.zh : a.en,
              excludeSemantics: true,
              child: Pressable(
                key: ValueKey('frAv-${a.id}'),
                scale: .92,
                haptic: 'select',
                onTap: () => setState(() => av = a.id),
                child: CustomPaint(foregroundPainter: a.id == av ? AvatarRing(pal.dark) : null, child: SkyAvatar(a.id, size: size)),
              ),
            ),
          ),
        ),
      ),
      Opacity(opacity: busy ? .55 : 1, child: Btn(_l(context, 'Continue', '继续'), key: const ValueKey('frNameGo'), onTap: _go)),
    ]);
  }
}

// ---------- a new group ----------
void frNewGroup(BuildContext context, Store s, {required void Function(String gid) open}) {
  final f = s.friends;
  if (f.groups.length >= frMaxGroups) return Toast.show(context, frErrorText('group_cap', Lang.of(context)));
  Haptics.play('light');
  if (f.profile == null) return frNameSheet(context, s, next: (r) => frSheet(r, (c) => _New(s: s, open: open)));
  frSheet(context, (c) => _New(s: s, open: open));
}

class _New extends StatefulWidget {
  final Store s;
  final void Function(String gid) open;
  const _New({required this.s, required this.open});
  @override
  State<_New> createState() => _NewState();
}

class _NewState extends State<_New> {
  final _in = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final n = cleanName(_in.text, frGroupNameMax), f = widget.s.friends;
    if (!validName(n, frGroupNameMax)) return Toast.show(context, _l(context, 'Add a group name first.', '先给小组起个名字。'));
    if (busy) return;
    setState(() => busy = true);
    try {
      final gid = await f.createGroup(n);
      Haptics.play('success');
      f.loading = false;
      await f.refresh();
      widget.open(gid);
      if (mounted) _swap(context, (r) => frInviteSheet(r, widget.s, gid, n));
    } catch (e) {
      if (!mounted) return;
      setState(() => busy = false);
      if (frErrorKey(e) == 'no_profile') {
        f.profile = null;
        return _swap(context, (r) => frNameSheet(r, widget.s, next: (r2) => frSheet(r2, (c) => _New(s: widget.s, open: widget.open))));
      }
      _fail(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    SheetHead(_l(context, 'New group', '新建小组')),
    const SizedBox(height: 10),
    _Field(label: _l(context, 'Group name', '小组名称'), ctl: _in, max: frGroupNameMax, k: 'frGroupIn', onDone: _go),
    Note(_l(context, 'Up to $frMaxMembers people.', '最多 $frMaxMembers 人。')),
    // the name the group will see, changeable before the group is made (Tengbo, 2026-11-30)
    Group(children: [
      _Row('frNewName', Ph.cn(Ph.user, _personD), 'grey', _l(context, 'Your name', '你的名字'),
          value: (widget.s.friends.profile?['display_name'] as String?) ?? '',
          onTap: () => _swap(context, (r) => frNameSheet(r, widget.s, next: (r2) => frSheet(r2, (c) => _New(s: widget.s, open: widget.open))))),
    ]),
    Opacity(opacity: busy ? .55 : 1, child: Btn(_l(context, 'Create and invite', '创建并邀请'), key: const ValueKey('frCreate'), onTap: _go)),
  ]);
}

// ---------- the invite: QR code, code, Share link, Copy ----------
void frInviteSheet(BuildContext context, Store s, String gid, String name) => frSheet(context, (c) => _Invite(s: s, gid: gid, name: name));

class _Invite extends StatefulWidget {
  final Store s;
  final String gid, name;
  const _Invite({required this.s, required this.gid, required this.name});
  @override
  State<_Invite> createState() => _InviteState();
}

class _InviteState extends State<_Invite> {
  FrRow? inv;

  @override
  void initState() {
    super.initState();
    widget.s.friends.invite(widget.gid).then((r) {
      if (!mounted) return;
      if (r == null) {
        _gone(_nav(context), frErrorText('no_invite', Lang.of(context)));
        return;
      }
      // a group has up to four people (groups that were bigger before 0.274.0 keep theirs, but take no one new)
      if (((r['member_count'] as num?)?.toInt() ?? 0) >= frMaxMembers) {
        _gone(_nav(context), frErrorText('full', Lang.of(context)));
        return;
      }
      setState(() => inv = r);
    }).catchError((Object e) {
      if (!mounted) return;
      _gone(_nav(context), _errText(context, e));
    });
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), i = inv;
    if (i == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [SheetHead(_l(context, 'Invite friends', dz('邀请朋友'))), const Note('…')]);
    }
    final code = i['code'] as String? ?? '', link = joinLink(frJoinBase, code);
    if (FrPaper.of(context) != null) return _paper(context, i, code, link);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(_l(context, 'Invite friends', dz('邀请朋友'))),
      const SizedBox(height: 10),
      Center(
        child: Semantics(
          image: true,
          label: _l(context, 'QR code for the invite', '邀请二维码'),
          child: LayoutBuilder(builder: (c, b) {
            final w = (b.maxWidth * .6).clamp(0.0, 220.0);
            return Container(
              key: const ValueKey('frQr'),
              width: w + 24,
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(top: 4, bottom: 16),
              decoration: BoxDecoration(color: const Color(0xFFFFFFFF), borderRadius: BorderRadius.circular(14)),
              child: AspectRatio(aspectRatio: 1, child: CustomPaint(painter: QrPainter(qrMatrix(link)))),
            );
          }),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(children: [
          Text(_l(context, 'Invite code', '邀请码'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: pal.label2)),
          const SizedBox(height: 2),
          Text(formatCode(code), key: const ValueKey('frCodeBig'), style: TextStyle(fontSize: 28, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: 3.9, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()])),
        ]),
      ),
      InviteButtons(s: widget.s, link: link, name: widget.name, code: code),
      // the round buttons keep 20 points below their labels, then this line
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Text(_l(context, 'Valid for 7 days. Share it only with people you know.', '7 天内有效，请只发给你认识的人。'), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, color: pal.label2)),
      ),
    ]);
  }

  /// On the page's paper (轻伴, 0.345.0): who is in the group and the free seat, how many seats are left said large, the
  /// code with its QR code beside it, then the ways to send it.
  Widget _paper(BuildContext context, FrRow i, String code, String link) {
    final pal = Palette.of(context), f = widget.s.friends;
    final left = math.max(1, frMaxMembers - ((i['member_count'] as num?)?.toInt() ?? 1));
    final faces = _facesOf(f, widget.gid);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _PaperTop(faces.take(frMaxMembers - 1).toList(), seat: true),
      _PaperSay('还有\n$left 个位子', one: '还有 $left 个位子', small: '7 天内有效，请只发给你认识的人。'),
      Container(
        margin: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
        decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(24)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('邀请码', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: pal.label2)),
              const SizedBox(height: 4),
              Text(
                formatCode(code).replaceFirst(' ', '\n'),
                key: const ValueKey('frCodeBig'),
                semanticsLabel: formatCode(code).split('').join(' '),
                textScaler: TextScaler.noScaling,
                style: TextStyle(fontSize: 30, height: 1.18, fontWeight: FontWeight.w700, letterSpacing: 4, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ]),
          ),
          Semantics(
            image: true,
            label: '邀请二维码',
            child: Container(
              key: const ValueKey('frQr'),
              width: 116,
              height: 116,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(color: const Color(0xFFFFFFFF), borderRadius: BorderRadius.circular(14)),
              child: CustomPaint(painter: QrPainter(qrMatrix(link))),
            ),
          ),
        ]),
      ),
      InviteButtons(s: widget.s, link: link, name: widget.name, code: code, gid: widget.gid, paper: true),
    ]);
  }
}

/// The faces of the people in a group, one over the edge of the next, and a dashed seat after them while one is free.
class FrFaces extends StatelessWidget {
  final List<(String? avatar, String uid)> people;
  final bool seat;
  final double size;
  const FrFaces(this.people, {super.key, this.seat = false, this.size = 48});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), step = size - 10, n = people.length + (seat ? 1 : 0);
    if (n == 0) return SizedBox(height: size);
    return ExcludeSemantics(
      child: SizedBox(
        width: step * (n - 1) + size,
        height: size,
        child: Stack(children: [
          for (final (i, (a, uid)) in people.indexed)
            Positioned(
              left: step * i,
              // a rim in the paper's colour parts each face from the one under it
              child: Container(
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: pal.bg, width: 2.5), color: pal.bg),
                child: SkyAvatar(avatarNowId(a ?? '') ?? a, uid: uid, size: size - 5),
              ),
            ),
          if (seat)
            Positioned(
              left: step * people.length,
              child: SizedBox.square(
                key: const ValueKey('frSeatFree'),
                dimension: size,
                child: CustomPaint(painter: _SeatPainter(pal.label.withValues(alpha: .46), pal.bg), child: Center(child: LineIcon(LineIcon.plus, size: 20, stroke: 1.8, color: pal.label.withValues(alpha: .7)))),
              ),
            ),
        ]),
      ),
    );
  }
}

/// A free seat: a dashed ring on the paper.
class _SeatPainter extends CustomPainter {
  final Color line, paper;
  _SeatPainter(this.line, this.paper);
  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2 - 2.5, o = s.center(Offset.zero);
    c.drawCircle(o, r + 2.5, Paint()..color = paper);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..color = line;
    const n = 22;
    for (var i = 0; i < n; i++) {
      c.drawArc(Rect.fromCircle(center: o, radius: r), i * 2 * math.pi / n, 2 * math.pi / n * .55, false, p);
    }
  }

  @override
  bool shouldRepaint(_SeatPainter o) => o.line != line || o.paper != paper;
}

/// The top of a sheet on the page's paper: the group's faces on the left and the round way out on the right.
class _PaperTop extends StatelessWidget {
  final List<(String? avatar, String uid)> people;
  final bool seat;

  /// The join sheet never had the round close: "暂不加入" is its way out, and it turns the invite down.
  final bool close;
  const _PaperTop(this.people, {this.seat = false, this.close = true});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    return Padding(
      // the first face's rim is 2.5 points of paper, so its picture begins 24 points in, with the words under it
      padding: const EdgeInsets.fromLTRB(21.5, 2, 17, 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Align(alignment: Alignment.centerLeft, child: FrFaces(people, seat: seat))),
        if (close)
          Semantics(
            button: true,
            label: Lang2.close(context),
            child: GestureDetector(
              key: const ValueKey('frPaperClose'),
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).pop(),
              child: SizedBox.square(
                dimension: 44,
                child: Center(
                  child: Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
                    child: LineIcon(LineIcon.close, size: 18, stroke: 2.2, color: pal.label2),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// The large line of a sheet on the paper, as large as the phone has room for, and the quiet one under it.
class _PaperSay extends StatelessWidget {
  final String big;
  final String? small;

  /// [big] is two lines where the phone is tall enough; on a short one it is one line, a size down.
  final bool two;

  /// [big] on one line, where taking the break out is not enough ("还有 2 个位子").
  final String? one;
  const _PaperSay(this.big, {this.small, this.two = true, this.one});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), tall = MediaQuery.sizeOf(context).height >= 760 && MediaQuery.textScalerOf(context).scale(10) <= 12;
    final line = one ?? big.replaceAll('\n', ''), text = two && tall ? big : line;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
          header: true,
          label: line,
          excludeSemantics: true,
          child: two
              ? Text(text, key: const ValueKey('frSay'), style: TextStyle(fontSize: tall ? 46 : 32, height: tall ? 1.14 : 1.2, fontWeight: FontWeight.w700, letterSpacing: tall ? .5 : 0, color: pal.label))
              : FrHeroLines(text, key: const ValueKey('frSay'), style: TextStyle(fontSize: 30, height: 1.22, fontWeight: FontWeight.w700, color: pal.label)),
        ),
        if (small != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(small!, style: TextStyle(fontSize: 15, height: 1.5, color: pal.label2))),
      ]),
    );
  }
}

/// The people of the group [gid] as the page has them, you first; before the page has read them, only you.
List<(String? avatar, String uid)> _facesOf(Friends f, String gid) {
  final v = f.view, rows = v != null && v.id == gid ? (v.wk.b[6] ?? v.wk.b[v.wk.day] ?? const <FrRow>[]) : const <FrRow>[];
  if (rows.isNotEmpty) return [for (final r in f.ordered(rows, v)) (r['avatar'] as String?, r['user_id'] as String? ?? '')];
  final me = f.profile?['avatar'] as String?;
  return [(me, f.uid)];
}

/// The QR code's squares, black on the white card.
class QrPainter extends CustomPainter {
  final List<List<bool>> m;
  QrPainter(this.m);
  @override
  void paint(Canvas c, Size s) {
    final n = m.length, k = s.width / n, p = Paint()..color = const Color(0xFF000000);
    for (var y = 0; y < n; y++) {
      var x = 0;
      while (x < n) {
        if (m[y][x]) {
          final x0 = x;
          while (x < n && m[y][x]) {
            x++;
          }
          c.drawRect(Rect.fromLTWH(x0 * k, y * k, (x - x0) * k + .3, k + .3), p);
        } else {
          x++;
        }
      }
    }
  }

  @override
  bool shouldRepaint(QrPainter o) => o.m != m;
}

/// How the invite is sent (Tengbo picked "A · A row of round buttons", 9 Dec 2026, from
/// /mnt/project-files/fasting-app/invite-share/invite-share-options.png): four round buttons, like the top row of the
/// phone's own share sheet. Bluemoon: WhatsApp and Messages open with the invite already written (Messages first in the
/// US and Canada, where most people text, WhatsApp first everywhere else), then Copy and More (the share sheet, where
/// Instagram, Messenger, Telegram, WeChat and the rest are: they have no way to open a chat with words in it). 轻伴:
/// 微信 copies the invite (download link + code, [cnInviteText]), says how to paste it, then opens WeChat (no WeChat SDK yet), 保存二维码 puts the QR code
/// in Photos to send in WeChat or show in person, then 复制 and 更多.
class InviteButtons extends StatefulWidget {
  final Store s;
  final String link, name, code;
  final bool pad;

  /// On the page's paper (轻伴's invite sheet, 0.345.0): 微信 is one wide button and the other three a row of pills under it.
  final bool paper;
  final String gid;
  const InviteButtons({super.key, required this.s, required this.link, required this.name, required this.code, this.pad = true, this.paper = false, this.gid = ''});
  @override
  State<InviteButtons> createState() => _InviteButtonsState();
}

/// The words that go with the link (Share, WhatsApp, Messages), as before.
String inviteMessage(bool zh, String name, String link) => (zh ? '来轻伴和我一起断食：' : 'Fast with me on Bluemoon: ') + (name.isNotEmpty ? '“$name” ' : '') + link;

/// Where a friend in China gets 轻伴. While 轻伴 is in testing: the public TestFlight link of the external group
/// 内部粉丝群; once 轻伴断食 is on the App Store, put its App Store link here. Empty = tell them to search the App Store.
const cnGetLink = 'https://testflight.apple.com/join/F9PepAvY';

/// 轻伴's words for WeChat, Copy and More: where to get the app, then the code (not our invite link: that site is not
/// yet filed in China, and WeChat may block it; the friend types the code in 朋友 › 我有邀请码).
String cnInviteText(String code, {String get = cnGetLink}) =>
    '来轻伴和我一起断食吧！\n'
    '① ${get.isEmpty ? '在 App Store 搜索「轻伴断食」下载' : '下载轻伴：$get'}\n'
    '② 打开轻伴 › 搭子 › 我有邀请码，输入 ${formatCode(code)}';

/// Messages comes first where people text more than they WhatsApp: the US and Canada (by the phone's region).
bool messagesFirst(String? region) => const {'US', 'CA'}.contains(region?.toUpperCase());

/// Messages' link with the words in it: iPhone and Android write the body differently.
Uri smsUri(String text, {required bool ios}) => Uri.parse(ios ? 'sms:&body=${Uri.encodeComponent(text)}' : 'sms:?body=${Uri.encodeComponent(text)}');

class _InviteButtonsState extends State<InviteButtons> {
  String done = ''; // the button that just did its thing ('copy', 'save'), shown with a check for 1.6 seconds

  void _did(String k) {
    Haptics.play('light');
    if (!mounted) return;
    setState(() => done = k);
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (mounted && done == k) setState(() => done = '');
    });
  }

  Future<bool> _copy(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      return true;
    } catch (_) {
      if (mounted) Toast.show(context, Lang.of(context) ? '复制失败，请直接记下邀请码。' : 'Couldn’t copy. Select the code instead.');
      return false;
    }
  }

  Future<void> _whatsapp(String msg) async {
    Stats.log('invite_send');
    final t = Uri.encodeComponent(msg);
    // the app itself if it is on the phone, else WhatsApp's own page (which offers the app)
    if (await FrShare.open(Uri.parse('whatsapp://send?text=$t'))) return;
    await FrShare.open(Uri.parse('https://wa.me/?text=$t'));
  }

  Future<void> _messages(String msg) async {
    Stats.log('invite_send');
    if (!await FrShare.open(smsUri(msg, ios: defaultTargetPlatform == TargetPlatform.iOS)) && mounted) {
      Toast.show(context, Lang.of(context) ? '这台手机不能发短信，试试“更多”。' : 'This phone can’t send texts. Try More.');
    }
  }

  Future<void> _wechat() async {
    if (!await _copy(cnInviteText(widget.code))) return;
    Stats.log('invite_send');
    if (!mounted) return;
    // over the painting's page the same two sentences are a sheet of their own, said large, and WeChat opens from it
    if (FrHero.sheets && FrHero.page != null) {
      Haptics.play('success');
      final faces = _facesOf(widget.s.friends, widget.gid);
      void open(BuildContext root) => frSheet(root, (c) => _Copied(faces: faces));
      return widget.paper ? _swap(context, open) : open(context);
    }
    // say what to do in WeChat while the phone can still show it, then open WeChat
    _did('wx');
    Toast.show(context, '邀请已复制。到微信选朋友，长按粘贴。');
    await Future.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    if (!await FrShare.open(Uri.parse('weixin://')) && mounted) Toast.show(context, '邀请已复制，可以粘贴给朋友。');
  }

  Future<void> _saveQr() async {
    try {
      await FrShare.savePhoto(await inviteQrPng(widget.link, widget.code));
      Stats.log('invite_send');
      _did('save');
    } catch (_) {
      if (mounted) Toast.show(context, '没能保存。请在“设置”里允许轻伴添加照片。');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context);
    final msg = inviteMessage(zh, widget.name, widget.link);
    Widget round(String k, String label, Widget circle, VoidCallback onTap) => Expanded(
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Pressable(
          key: ValueKey(k),
          scale: .94,
          onTap: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: 60, height: 60, child: circle),
            const SizedBox(height: 7),
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: TextStyle(fontSize: 13, height: 1.25, fontWeight: FontWeight.w500, color: pal.label, letterSpacing: -.1))),
          ]),
        ),
      ),
    );
    Widget grey(String d, {bool fill = false, double stroke = 1.8}) => Container(
      decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: LineIcon(d, size: 26, stroke: stroke, color: pal.label, fill: fill),
    );
    final copy = round('frCopy', done == 'copy' ? (zh ? '已复制' : 'Copied') : (zh ? '复制' : 'Copy'), grey(done == 'copy' ? LineIcon.check : Ph.cn(Ph.copy, _copyD), stroke: done == 'copy' ? 2.2 : 1.8), () async {
      if (await _copy(isChina ? cnInviteText(widget.code) : widget.link)) _did('copy');
    });
    final more = round('frShare', zh ? '更多' : 'More', grey(Ph.cn(Ph.dots, _moreD), fill: true), () {
      Stats.log('invite_send');
      FrShare.share(isChina ? cnInviteText(widget.code) : msg).catchError((_) {});
    });
    if (widget.paper) {
      Widget pill(String k, String label, String d, int flex, VoidCallback onTap, {bool fill = false, bool ok = false}) => Expanded(
        flex: flex,
        child: Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: Pressable(
            key: ValueKey(k),
            scale: .96,
            onTap: onTap,
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(23)),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  LineIcon(ok ? LineIcon.check : d, size: 18, stroke: ok ? 2.2 : 1.8, color: pal.label, fill: fill && !ok),
                  const SizedBox(width: 6),
                  Text(label, maxLines: 1, style: TextStyle(fontSize: 15, height: 1.2, fontWeight: FontWeight.w500, color: pal.label)),
                ]),
              ),
            ),
          ),
        ),
      );
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 6),
        child: Column(key: const ValueKey('frSend'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _WxButton('frWx', '发给微信好友', _wechat),
          const SizedBox(height: 10),
          Row(children: [
            pill('frSaveQr', done == 'save' ? '已保存' : '保存二维码', Ph.download, 5, _saveQr, ok: done == 'save'),
            const SizedBox(width: 8),
            pill('frCopy', done == 'copy' ? '已复制' : '复制', Ph.copy, 3, () async {
              if (await _copy(cnInviteText(widget.code))) _did('copy');
            }, ok: done == 'copy'),
            const SizedBox(width: 8),
            pill('frShare', '更多', Ph.dots, 3, () {
              Stats.log('invite_send');
              FrShare.share(cnInviteText(widget.code)).catchError((_) {});
            }, fill: true),
          ]),
        ]),
      );
    }
    final List<Widget> row;
    if (isChina) {
      row = [
        round('frWx', done == 'wx' ? '已复制' : '微信', const ShareGlyph(ShareApp.wechat), _wechat),
        round('frSaveQr', done == 'save' ? '已保存' : '保存二维码', grey(done == 'save' ? LineIcon.check : Ph.download, stroke: done == 'save' ? 2.2 : 1.8), _saveQr),
        copy,
        more,
      ];
    } else {
      final wa = round('frWa', 'WhatsApp', const ShareGlyph(ShareApp.whatsapp), () => _whatsapp(msg));
      final ios = defaultTargetPlatform == TargetPlatform.iOS;
      final sms = round('frSms', zh ? (ios ? '信息' : '短信') : 'Messages', const ShareGlyph(ShareApp.messages), () => _messages(msg));
      row = [...(messagesFirst(FrShare.region()) ? [sms, wa] : [wa, sms]), copy, more];
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(widget.pad ? 16 : 0, 0, widget.pad ? 16 : 0, widget.pad ? 20 : 0),
      child: Row(key: const ValueKey('frSend'), crossAxisAlignment: CrossAxisAlignment.start, children: row),
    );
  }
}

const _copyD = 'M11.1 8.5H16.9A2.6 2.6 0 0 1 19.5 11.1V16.9A2.6 2.6 0 0 1 16.9 19.5H11.1A2.6 2.6 0 0 1 8.5 16.9V11.1A2.6 2.6 0 0 1 11.1 8.5Z|M15.5 8.5V6.6A2.1 2.1 0 0 0 13.4 4.5H6.6A2.1 2.1 0 0 0 4.5 6.6V13.4A2.1 2.1 0 0 0 6.6 15.5H8.5';
const _moreD = 'c 5.5 12 1.9|c 12 12 1.9|c 18.5 12 1.9';

/// 轻伴's 保存二维码: the invite's QR code on white with the code under it, as a PNG for Photos.
Future<Uint8List> inviteQrPng(String link, String code) async {
  const w = 900.0, q = 720.0, top = 90.0;
  final rec = ui.PictureRecorder(), c = Canvas(rec);
  final tp = TextPainter(
    text: TextSpan(text: '轻伴 · 邀请码 ${formatCode(code)}', style: const TextStyle(fontFamily: kFont, fontSize: 40, fontWeight: FontWeight.w600, color: Color(0xFF000000), letterSpacing: 1)),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: w - 80);
  final h = top + q + 44 + tp.height + 80;
  c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFFFFFFFF));
  c.save();
  c.translate((w - q) / 2, top);
  QrPainter(qrMatrix(link)).paint(c, const Size(q, q));
  c.restore();
  tp.paint(c, Offset((w - tp.width) / 2, top + q + 44));
  final img = await rec.endRecording().toImage(w.round(), h.round());
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

/// The wide button that goes to WeChat: solid in the paper's ink, as every main button of the page, with WeChat's own
/// mark on it.
class _WxButton extends StatelessWidget {
  final String k, label;
  final VoidCallback onTap;
  const _WxButton(this.k, this.label, this.onTap);
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        key: ValueKey(k),
        scale: .97,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: pal.tint, borderRadius: BorderRadius.circular(999)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const ShareGlyph(ShareApp.wechat, size: 26),
            const SizedBox(width: 9),
            Text(label, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: pal.onTint)),
          ]),
        ),
      ),
    );
  }
}

/// 「邀请已复制」 (轻伴, 0.345.0; Tengbo, 2027-01-01, of another app's page: "I really like this big font of invite sent for
/// example, very standing out"). The invite is on the clipboard, not sent: WeChat has no way in for an app without its
/// SDK, so the sheet says what was done and what to do there, and opens WeChat when she asks.
class _Copied extends StatelessWidget {
  final List<(String? avatar, String uid)> faces;
  const _Copied({required this.faces});
  @override
  Widget build(BuildContext context) => Column(key: const ValueKey('frCopied'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _PaperTop(faces.take(frMaxMembers - 1).toList(), seat: true),
        const _PaperSay('邀请\n已复制', small: '到微信选朋友，长按粘贴。'),
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 6),
          child: _WxButton('frWxOpen', '打开微信', () async {
            final nav = _nav(context), root = nav.context;
            nav.pop();
            if (!await FrShare.open(Uri.parse('weixin://')) && root.mounted) Toast.show(root, '邀请已复制，可以粘贴给朋友。');
          }),
        ),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Btn('回到小组', key: const ValueKey('frWxBack'), quiet: true, onTap: () => _nav(context).pop())),
      ]);
}

// ---------- joining with a code ----------
void frCodeSheet(BuildContext context, Store s, {required void Function(String gid) open, String err = ''}) {
  if (s.friends.groups.length >= frMaxGroups) return Toast.show(context, frErrorText('group_cap', Lang.of(context)));
  Haptics.play('light');
  frSheet(context, (c) => _Code(s: s, open: open, err: err));
}

class _Code extends StatefulWidget {
  final Store s;
  final void Function(String gid) open;
  final String err;
  const _Code({required this.s, required this.open, this.err = ''});
  @override
  State<_Code> createState() => _CodeState();
}

class _CodeState extends State<_Code> {
  final _in = TextEditingController();
  late String err = widget.err;
  bool busy = false;

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final zh = Lang.of(context), c = normalizeCode(codeFromText(_in.text).isNotEmpty ? codeFromText(_in.text) : _in.text);
    if (!validCode(c)) return setState(() => err = frErrorText('invalid', zh));
    if (busy) return;
    setState(() => busy = true);
    FrRow? row;
    try {
      row = await widget.s.friends.preview(c);
    } catch (e) {
      if (mounted) setState(() => busy = false);
      if (mounted) Toast.show(context, frErrorText(frErrorKey(e) == 'offline' ? 'offline' : 'failed', zh));
      return;
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (row == null) return setState(() => err = frErrorText('invalid', zh));
    final r = row;
    _swap(context, (root) => frConsentSheet(root, widget.s, c, r, open: widget.open));
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(_l(context, 'Invite code', '邀请码'), lede: _l(context, 'Type the 8 characters a friend sent you.', dz('输入朋友发给你的 8 位邀请码。'))),
      _Field(label: _l(context, 'Code', '邀请码'), ctl: _in, max: 12, hint: 'K7QM 4XD9', code: true, k: 'frCodeIn', onDone: _go),
      if (err.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Text(err, key: const ValueKey('frCodeErr'), style: TextStyle(fontSize: 15, height: 1.4, color: pal.red)),
        ),
      Opacity(opacity: busy ? .55 : 1, child: Btn(_l(context, 'Continue', '继续'), key: const ValueKey('frCodeGo'), onTap: _go)),
      Btn(_l(context, 'Scan QR code', '扫描二维码'), key: const ValueKey('frScan'), sec: true, onTap: () {
        Haptics.play('light');
        _swap(context, (root) => frScanSheet(root, widget.s, open: widget.open));
      }),
    ]);
  }
}

// ---------- scanning a QR code ----------
// The camera starts only when Scan QR code is tapped (the phone asks for the camera the first time). Each picture is
// read on the phone and thrown away: nothing is recorded, saved or sent.
void frScanSheet(BuildContext context, Store s, {required void Function(String gid) open}) => frSheet(context, (c) => _Scan(s: s, open: open));

class _Scan extends StatefulWidget {
  final Store s;
  final void Function(String gid) open;
  const _Scan({required this.s, required this.open});
  @override
  State<_Scan> createState() => _ScanState();
}

class _ScanState extends State<_Scan> {
  String? err; // the camera couldn't start: said in red, for good
  bool done = false, bad = false; // bad: the last QR code wasn't an invite (said for 2.2 seconds)
  Timer? _bad;

  @override
  void dispose() {
    _bad?.cancel();
    super.dispose();
  }

  String _hint(bool zh) => zh ? dz('把相机对准朋友手机上的二维码。不会录像，也不会保存任何内容。') : 'Point the camera at the QR code on your friend’s phone. Nothing is recorded or saved.';

  Future<void> _text(String t) async {
    if (done || !mounted) return;
    final zh = Lang.of(context), c = codeFromText(t);
    if (c.isEmpty) {
      // anything else (a web address, a payment code): say so for a moment, then keep looking
      if (bad) return;
      setState(() => bad = true);
      _bad = Timer(const Duration(milliseconds: 2200), () {
        if (mounted) setState(() => bad = false);
      });
      return;
    }
    setState(() => done = true);
    Haptics.play('success');
    final f = widget.s.friends, nav = _nav(context);
    FrRow? row;
    try {
      row = await f.preview(c);
    } catch (e) {
      if (mounted) _gone(nav, frErrorText(frErrorKey(e) == 'offline' ? 'offline' : 'failed', zh));
      return;
    }
    if (!mounted) return;
    final r = row;
    if (r == null) {
      f.joinCode = '';
      f.save();
      return _swap(context, (root) => frCodeSheet(root, widget.s, open: widget.open, err: frErrorText('invalid', zh)));
    }
    _swap(context, (root) => frConsentSheet(root, widget.s, c, r, open: widget.open));
  }

  void _error(bool denied) {
    if (!mounted) return;
    final zh = Lang.of(context);
    setState(() => err = denied
        ? (zh ? '相机权限已关闭。可以在设置里允许，或改为输入邀请码。' : 'Camera access is off. You can allow it in Settings, or type the code instead.')
        : (zh ? '无法启动相机，请改为输入邀请码。' : 'Couldn’t start the camera. Type the code instead.'));
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context);
    final shown = err ?? (bad ? (zh ? '这不是轻伴的邀请。' : 'That isn’t a Bluemoon invite.') : _hint(zh)), red = err != null || bad;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(_l(context, 'Scan QR code', '扫描二维码')),
      // the web app's .fr-scan: a square of camera, rounded 18, with the aiming square and the dimmed edge (.fr-sq)
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: AspectRatio(
          aspectRatio: 1,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Semantics(
              label: _l(context, 'Camera view', '相机画面'),
              child: ColoredBox(
                color: const Color(0xFF000000),
                child: LayoutBuilder(builder: (c, b) {
                  final inset = b.maxWidth * .18;
                  return Stack(fit: StackFit.expand, children: [
                    if (!done) FrScan.camera(onText: _text, onError: _error),
                    IgnorePointer(child: CustomPaint(key: const ValueKey('frSq'), painter: _AimPainter(inset))),
                  ]);
                }),
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Semantics(
          liveRegion: true,
          child: Text(shown, key: const ValueKey('frScanNote'), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, color: red ? pal.red : pal.label2)),
        ),
      ),
      Btn(_l(context, 'Type the code instead', '改为输入邀请码'), key: const ValueKey('frScanType'), quiet: true, onTap: () {
        Haptics.play('light');
        _swap(context, (root) => frCodeSheet(root, widget.s, open: widget.open));
      }),
    ]);
  }
}

/// The aiming square: 18% in from each edge, a 2.5-point white line rounded 18, the camera dimmed around it.
class _AimPainter extends CustomPainter {
  final double inset;
  _AimPainter(this.inset);
  @override
  void paint(Canvas c, Size s) {
    final sq = RRect.fromRectAndRadius(Rect.fromLTWH(inset, inset, s.width - 2 * inset, s.height - 2 * inset), const Radius.circular(18));
    c.drawPath(Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & s), Path()..addRRect(sq)), Paint()..color = const Color(0x47000000));
    c.drawRRect(sq.deflate(1.25), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = const Color(0xD9FFFFFF));
  }

  @override
  bool shouldRepaint(_AimPainter o) => o.inset != inset;
}

/// The phone's camera, reading QR codes only, from the back camera.
class _PhoneCamera extends StatefulWidget {
  final void Function(String text) onText;
  final void Function(bool denied) onError;
  const _PhoneCamera({required this.onText, required this.onError});
  @override
  State<_PhoneCamera> createState() => _PhoneCameraState();
}

class _PhoneCameraState extends State<_PhoneCamera> {
  final _ctl = MobileScannerController(formats: const [BarcodeFormat.qrCode], facing: CameraFacing.back, detectionSpeed: DetectionSpeed.normal);
  bool _said = false;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MobileScanner(
        controller: _ctl,
        fit: BoxFit.cover,
        onDetect: (cap) {
          for (final b in cap.barcodes) {
            final t = b.rawValue;
            if (t != null && t.isNotEmpty) return widget.onText(t);
          }
        },
        errorBuilder: (context, e) {
          if (!_said) {
            _said = true;
            WidgetsBinding.instance.addPostFrameCallback((_) => widget.onError(e.errorCode == MobileScannerErrorCode.permissionDenied));
          }
          return const SizedBox.expand();
        },
      );
}

/// What joining shares, said plainly, before joining.
void frConsentSheet(BuildContext context, Store s, String code, FrRow g, {required void Function(String gid) open}) => frSheet(context, (c) => _Consent(s: s, code: code, g: g, open: open));

class _Consent extends StatefulWidget {
  final Store s;
  final String code;
  final FrRow g;
  final void Function(String gid) open;
  const _Consent({required this.s, required this.code, required this.g, required this.open});
  @override
  State<_Consent> createState() => _ConsentState();
}

class _ConsentState extends State<_Consent> {
  bool busy = false;
  Friends get f => widget.s.friends;

  void _again(BuildContext root) => frConsentSheet(root, widget.s, widget.code, widget.g, open: widget.open);

  Future<void> _join() async {
    if (busy) return;
    if (f.profile == null) return _swap(context, (r) => frNameSheet(r, widget.s, next: _again));
    // one group of up to four people; the server says the same once supabase/friends_free_cap.sql has run
    // (an invite to a group of one's own goes through: the server answers 'already' and it opens)
    final mine = f.groups.any((g) => g['name'] == widget.g['group_name']);
    final full = !mine && ((widget.g['member_count'] as num?)?.toInt() ?? 0) >= frMaxMembers;
    if (!mine && (f.groups.length >= frMaxGroups || full)) {
      final root = _nav(context).context;
      _nav(context).pop();
      return Toast.show(root, frErrorText(full ? 'full' : 'group_cap', Lang.of(root)));
    }
    setState(() => busy = true);
    try {
      final (st, gid) = await f.join(widget.code);
      if (!mounted) return;
      setState(() => busy = false);
      if (st == 'ok' || st == 'already') {
        f.joinCode = '';
        f.previewRow = null;
        f.save();
        _nav(context).pop();
        Haptics.play('success');
        f.loading = false;
        await f.refresh();
        if (gid != null) widget.open(gid);
        f.publish(force: true);
        return;
      }
      if (st == 'no_profile') {
        f.profile = null;
        return _swap(context, (r) => frNameSheet(r, widget.s, next: _again));
      }
      if (st != 'too_many' && st != 'cap') f.previewRow = null;
      final root = _nav(context).context;
      _nav(context).pop();
      Toast.show(root, frErrorText(st, Lang.of(root)));
    } catch (e) {
      if (!mounted) return;
      setState(() => busy = false);
      _fail(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), g = widget.g, n = (g['member_count'] as num?)?.toInt() ?? 1, zh = Lang.of(context);
    final avs = [for (final a in (g['avatars'] as List? ?? const [])) '$a'];
    final inviter = g['inviter_name'] as String? ?? '';
    final lede = (inviter.isNotEmpty ? '${_l(context, 'Invited by ', '邀请人 ')}$inviter · ' : '') + (zh ? '$n / $frMaxMembers 人' : '$n of $frMaxMembers people');
    if (FrPaper.of(context) != null) {
      // on the page's paper: the faces, the question large, and the two lists as plain words, from the left as the page is
      Widget say(String t, String d) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: pal.label)),
          const SizedBox(height: 3),
          Text(d, style: TextStyle(fontSize: 15, height: 1.45, color: pal.label2)),
        ]),
      );
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (avs.isNotEmpty) _PaperTop([for (final a in avs) (a, '')], close: false),
        _PaperSay('加入“${g['group_name'] ?? ''}”？', small: lede, two: false),
        const SizedBox(height: 20),
        say('小组能看到', '你的名字和头像、你是否在断食或休息、你的计划小时数，以及连续天数。'),
        say('小组看不到', '已断食的时长、时间、你的位置或体重。'),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 22),
          child: Text('你可以随时停止分享或退出。', style: TextStyle(fontSize: 15, height: 1.45, color: pal.label2)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Opacity(opacity: busy ? .55 : 1, child: Btn('加入小组', key: const ValueKey('frJoin'), onTap: _join)),
            Btn('暂不加入', key: const ValueKey('frJoinNo'), quiet: true, onTap: () {
              f.joinCode = '';
              f.save();
              _nav(context).pop();
            }),
          ]),
        ),
      ]);
    }
    Widget see(String t, String d) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: pal.label)),
        const SizedBox(height: 4),
        Text(d, style: TextStyle(fontSize: 15, height: 1.4, color: pal.label2)),
      ]),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 6),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: Text('${_l(context, 'Join “', '加入“')}${g['group_name'] ?? ''}${_l(context, '”?', '”？')}', textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: -.3, color: pal.label)),
      ),
      if (avs.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 4, 0, 12),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < avs.length; i++)
              Transform.translate(
                offset: Offset(-8.0 * i, 0),
                child: Container(decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: pal.bg, width: 2)), child: SkyAvatar(avatarNowId(avs[i]) ?? avatarIds.first.$1, size: 40)),
              ),
          ]),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Text(lede, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, color: pal.label2)),
      ),
      Group(children: [
        see(_l(context, 'The group sees', '小组能看到'), _l(context, 'Your name and sky picture, whether you are fasting, resting or not, your plan in hours, and your days in a row.', '你的名字和头像、你是否在断食或休息、你的计划小时数，以及连续天数。')),
        see(_l(context, 'The group never sees', '小组看不到'), _l(context, 'Hours fasted, times, where you are, or your weight.', '已断食的时长、时间、你的位置或体重。')),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Text(_l(context, 'You can stop sharing or leave any time.', '你可以随时停止分享或退出。'), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, color: pal.label2)),
      ),
      Opacity(opacity: busy ? .55 : 1, child: Btn(_l(context, 'Join group', '加入小组'), key: const ValueKey('frJoin'), onTap: _join)),
      Btn(_l(context, 'Not now', '暂不加入'), key: const ValueKey('frJoinNo'), quiet: true, onTap: () {
        f.joinCode = '';
        f.save();
        _nav(context).pop();
      }),
    ]);
  }
}

// ---------- one person ----------
void frWhoSheet(BuildContext context, Store s, String uid) {
  final f = s.friends, w = f.view?.wk;
  if (w == null || (f.rowOf(uid, w.day) ?? f.rowOf(uid, 6)) == null) return;
  frSheet(context, (c) => ListenableBuilder(listenable: f, builder: (c, _) => _Who(s: s, uid: uid)));
}

class _Who extends StatelessWidget {
  final Store s;
  final String uid;
  const _Who({required this.s, required this.uid});
  @override
  Widget build(BuildContext context) {
    final f = s.friends, v = f.view, pal = Palette.of(context), zh = Lang.of(context);
    if (v == null) return const SizedBox(height: 120);
    final w = v.wk, x = f.rowOf(uid, w.day) ?? f.rowOf(uid, 6);
    if (x == null) return const SizedBox(height: 120);
    final d = frDisc(x), today = f.rowOf(uid, 6) ?? x, done = today['cheered_by_me'] == true;
    // Ramadan's family table (0.190.0): today's line is the one word, and no crown
    final ram = !isChina && w.day == 6 && s.ramMode(Friends.clock());
    return Column(key: const ValueKey('frWho'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(x['display_name'] as String? ?? ''),
      const SizedBox(height: 10),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Row(children: [
          Crowned(on: !ram && frCrown(x), size: 44, child: SkyAvatar(x['avatar'] as String?, uid: uid, size: 44)),
          const SizedBox(width: 12),
          Expanded(child: Text('${frDayLong(w, w.day, zh)} · ${ram ? frRamWord(x, zh) : frRowText(x, zh)}', key: const ValueKey('frWhoLine'), style: TextStyle(fontSize: 15, height: 1.3, color: pal.label2))),
          const SizedBox(width: 12),
          FrDiscView(kind: d.kind, fill: d.fill, size: 44),
        ]),
      ),
      // days in a row, in words (0.132.0). The week of discs that stood here went: the group's own day strip shows each day
      // (Tengbo, 2 Dec 2026).
      if (frStreak(today) > 0)
        Container(
          key: const ValueKey('frWhoStreak'),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
          decoration: BoxDecoration(color: pal.bg, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            CustomPaint(size: const Size.square(24), painter: SparkPainter()),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(frStreakText(frStreak(today), zh), style: TextStyle(fontSize: 17, height: 1.25, fontWeight: FontWeight.w600, letterSpacing: -.2, color: pal.label)),
                const SizedBox(height: 1),
                Text(
                  x['is_me'] == true ? (zh ? '每天都达成了自己的目标' : 'Each day you reached your own goal') : (zh ? '每天都达成了自己的目标' : 'Each day they reached their own goal'),
                  style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2, letterSpacing: -.1),
                ),
              ]),
            ),
          ]),
        ),
      if (f.cheerable(today))
        Btn(
          done ? (zh ? '已加油' : 'Cheered') : frCheerSaid(x['display_name'] as String? ?? '', f.cheeredMe(uid), zh),
          key: const ValueKey('frWhoCheer'),
          sec: done,
          onTap: done ? null : () => frCheer(context, s, today),
        ),
      // Report moved to the group's settings (0.132.0): on a friend's own sheet it read as a way to tell on them
      if (x['is_me'] != true && v.role == 'owner')
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Group(children: [
            _Row('frRemove', Ph.cn(Ph.signOut, _exitD), 'red', zh ? '移出小组' : 'Remove from group', chev: false, red: true, onTap: () => _confirm(context, zh ? '移出${x['display_name']}？' : 'Remove ${x['display_name']}?', zh ? '对方会离开这个小组，只有你再发新的邀请才能重新加入。' : 'They leave this group. They can join again only with a new invite from you.', zh ? '移出' : 'Remove', () async {
                await f.remove(v.id, uid);
                v.n = v.n > 1 ? v.n - 1 : 1;
                f.loading = false;
                f.refresh();
                f.loadBoard(true);
                return zh ? '已移出${x['display_name']}' : 'Removed ${x['display_name']}';
              })),
          ]),
        ),
    ]);
  }
}

/// A careful step: centred title and line, Cancel, and the red button. [go] returns the toast to show once it is done.
void _confirm(BuildContext context, String title, String lede, String goLabel, Future<String> Function() go) => _swap(context, (root) => frSheet(root, (c) => _Confirm(title: title, lede: lede, goLabel: goLabel, go: go)));

class _Confirm extends StatefulWidget {
  final String title, lede, goLabel;
  final Future<String> Function() go;
  const _Confirm({required this.title, required this.lede, required this.goLabel, required this.go});
  @override
  State<_Confirm> createState() => _ConfirmState();
}

class _ConfirmState extends State<_Confirm> {
  bool busy = false;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const SizedBox(height: 6),
    ctrHead(context, widget.title, widget.lede),
    Btn(_l(context, 'Cancel', '取消'), sec: true, onTap: () => _nav(context).pop()),
    Opacity(
      opacity: busy ? .55 : 1,
      child: Btn(widget.goLabel, key: const ValueKey('frConfirm'), danger: true, onTap: () async {
        if (busy) return;
        setState(() => busy = true);
        try {
          final msg = await widget.go();
          if (!context.mounted) return;
          final root = _nav(context).context;
          _nav(context).pop();
          Toast.show(root, msg);
        } catch (e) {
          if (!context.mounted) return;
          setState(() => busy = false);
          _fail(context, e);
        }
      }),
    ),
  ]);
}

/// A silent Cheer, one per friend per day; the toast can take it back.
/// [from]: where on the screen the Cheer button was, so the star sets off from your finger. The "Cheered" toast waits until the
/// star has landed (0.152.0: it used to drop over the sky at the same moment) and leaves when it always did.
/// 拍一拍: one tap, no Undo (the notification goes at once), a toast that says it went.
Future<void> frPat(BuildContext context, Store s, FrRow x) async {
  final f = s.friends, zh = Lang.of(context), nav = _nav(context);
  if (!f.pattable(x)) return;
  Haptics.play('medium');
  final name = x['display_name'] as String? ?? '', e = await f.pat(x);
  if (!nav.mounted) return;
  Toast.show(nav.context, e.isNotEmpty ? frErrorText(e, zh) : (zh ? '你拍了拍 $name 👋' : 'You poked $name 👋'));
}

Future<void> frCheer(BuildContext context, Store s, FrRow x, {Offset? from}) async {
  final f = s.friends, v = f.view, zh = Lang.of(context), nav = _nav(context);
  if (v == null || x['cheered_by_me'] == true || !f.cheerable(x)) return;
  Haptics.play('light');
  final name = x['display_name'] as String? ?? '';
  try {
    final late = from != null && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final t0 = DateTime.now().millisecondsSinceEpoch, to = x['user_id'] as String? ?? '', landed = Completer<void>();
    void hit() {
      if (f.fx.landed.value?.$1 == to && !landed.isCompleted) landed.complete();
    }
    if (late) f.fx.landed.addListener(hit);
    try {
      await f.cheer(x, from: from);
      if (late) await Future.any([landed.future, Future<void>.delayed(const Duration(milliseconds: frToastWait))]);
    } finally {
      f.fx.landed.removeListener(hit);
    }
    final waited = late ? math.min(frToastWait, DateTime.now().millisecondsSinceEpoch - t0) : 0;
    if (nav.mounted && x['cheered_by_me'] == true) {
      Toast.show(nav.context, zh ? '已给$name加油' : 'Cheered $name', stay: 5600 - waited, undo: zh ? '撤销' : 'Undo', onUndo: () {
        Haptics.play('light');
        f.unCheer(v, x);
      });
    }
  } catch (e) {
    if (nav.mounted) Toast.show(nav.context, frErrorText(frErrorKey(e), zh));
  }
}

/// The longest the toast waits after a Cheer from a button: it shows as the star lands on their star (0.95 s, or about 1.3 s when
/// the page first glides to show it), and never later than this, so Undo still ends in time.
const frToastWait = 1800;

// ---------- the group's settings ----------
void frSettingsSheet(BuildContext context, Store s) {
  final v = s.friends.view;
  if (v == null) return;
  frSheet(context, (c) => _Settings(s: s, v: v));
}

class _Settings extends StatefulWidget {
  final Store s;
  final FrView v;
  const _Settings({required this.s, required this.v});
  @override
  State<_Settings> createState() => _SettingsState();
}

class _SettingsState extends State<_Settings> {
  List<FrRow>? roster;
  bool sharing = true;
  Friends get f => widget.s.friends;

  @override
  void initState() {
    super.initState();
    f.roster(widget.v.id).then((r) {
      if (!mounted) return;
      final me = r.where((m) => m['is_me'] == true).firstOrNull;
      setState(() {
        roster = r;
        sharing = me == null || me['sharing'] != false;
        widget.v.n = r.length;
      });
    }).catchError((Object e) {
      if (!mounted) return;
      _gone(_nav(context), _errText(context, e));
    });
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context), v = widget.v, r = roster;
    String l(String en, String z) => zh ? z : en;
    if (r == null) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [SheetHead(v.name), const Note('…')]);
    final s = widget.s;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(v.name),
      const SizedBox(height: 10),
      Group(children: [
        for (final m in r)
          Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(children: [
              SkyAvatar(m['avatar'] as String?, uid: m['user_id'] as String? ?? '', size: 32),
              const SizedBox(width: 12),
              Expanded(child: Text(m['display_name'] as String? ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: pal.label))),
              Text([if (m['is_me'] == true) l('You', '我'), if (m['role'] == 'owner') l('Owner', '群主')].join(' · '), style: TextStyle(fontSize: 13, color: pal.label2)),
            ]),
          ),
      ]),
      Group(children: [
        Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(children: [
            Expanded(child: Text(l('Share my status', '分享我的状态'), style: TextStyle(fontSize: 17, color: pal.label))),
            SizedBox(
              width: 51,
              height: 31,
              child: OverflowBox(
                maxHeight: 48,
                child: CupertinoSwitch(
                  key: const ValueKey('frSharing'),
                  value: sharing,
                  activeTrackColor: pal.tint,
                  // on the page's paper the track is the ink, cream at night: a white knob would be lost on it
                  thumbColor: FrPaper.of(context) != null && sharing ? pal.onTint : null,
                  inactiveTrackColor: pal.fill2,
                  onChanged: (on) async {
                    Haptics.play('light');
                    setState(() => sharing = on);
                    try {
                      await f.setSharing(v.id, on);
                      f.loadBoard(false);
                    } catch (e) {
                      if (!mounted) return;
                      setState(() => sharing = !on);
                      Toast.show(this.context, _errText(this.context, e));
                    }
                  },
                ),
              ),
            ),
          ]),
        ),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 8), // .gf: pulled 8 up under its group (margin-top -8), 16 below
        child: Transform.translate(offset: const Offset(0, -8), child: Text(l('When it’s off, this group sees you as resting.', '关闭后，这个小组会看到你在休息。'), style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2))),
      ),
      Group(children: [
        _Row('frSetInvite', Ph.cn(Ph.userPlus, _plusD), 'gold', l('Invite friends', dz('邀请朋友')), onTap: () => _swap(context, (root) => frInviteSheet(root, s, v.id, v.name))),
        if (v.role == 'owner') _Row('frRename', Ph.cn(Ph.pencil, _penD), 'grey', l('Rename group', '重命名小组'), onTap: () => _swap(context, (root) => frSheet(root, (c) => _Rename(s: s, v: v)))),
        // your own name, which every group you are in shows (Tengbo, 2026-11-30: the owner could not change it after creating)
        _Row('frSetName', Ph.cn(Ph.user, _personD), 'grey', l('Your name in groups', '我的名字'), value: (f.profile?['display_name'] as String?) ?? '', onTap: () => _swap(context, (root) => frNameSheet(root, s))),
      ]),
      // one group is the free limit (0.272.0): no second one to make or join
      if (f.groups.length == 1 && frMaxGroups > 1)
        Group(children: [
          _Row('frSetNew', Ph.cn(Ph.plus, _plusD), 'gold', l('New group', '新建小组'), onTap: () => _swap(context, (root) => frNewGroup(root, s, open: _opener(s)))),
          _Row('frSetCode', Ph.cn(Ph.key, _linkD), 'gold', l('Join with a code', '用邀请码加入'), onTap: () => _swap(context, (root) => frCodeSheet(root, s, open: _opener(s)))),
        ]),
      // someone's name is not okay: every group can report it (the stores ask for this wherever people choose names)
      if (r.any((m) => m['is_me'] != true))
        Group(children: [
          _Row('frReport', Ph.cn(Ph.flag, _flagD), 'grey', l('Report someone', '举报成员'), onTap: () => _swap(context, (root) => frSheet(root, (c) => _ReportPick(s: s, v: v, people: [for (final m in r) if (m['is_me'] != true) m])))),
        ]),
      Group(children: [
        _Row('frLeave', Ph.cn(Ph.signOut, _exitD), 'red', l('Leave group', '退出小组'), chev: false, red: true, onTap: () {
          final many = v.role == 'owner' && v.n > 1;
          _confirm(
            context,
            '${l('Leave “', '退出“')}${v.name}${l('”?', '”？')}',
            many ? l('Someone else becomes the owner. You can join again with a new invite.', '小组会交给另一位成员。你可以用新的邀请再次加入。') : l('You can join again with a new invite.', '你可以用新的邀请再次加入。'),
            l('Leave group', '退出小组'),
            () async {
              await f.leave(v.id);
              f.loading = false;
              f.refresh();
              return '${l('You left “', '你已退出“')}${v.name}${l('”', '”')}';
            },
          );
        }),
      ]),
    ]);
  }
}

/// Report someone: pick the person, then the same careful step as before.
class _ReportPick extends StatelessWidget {
  final Store s;
  final FrView v;
  final List<FrRow> people;
  const _ReportPick({required this.s, required this.v, required this.people});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(zh ? '举报成员' : 'Report someone', lede: zh ? '成员的名字不合适，或有人不该在这里？轻伴团队会查看，对方不会知道是谁举报的。' : 'A name that isn’t okay, or someone who shouldn’t be here? We’ll take a look. They won’t be told who reported.'),
      Group(children: [
        for (final m in people)
          Pressable(
            key: ValueKey('frReport-${m['user_id']}'),
            onTap: () {
              Haptics.play('light');
              final name = m['display_name'] as String? ?? '', uid = m['user_id'] as String? ?? '';
              _confirm(context, zh ? '举报$name？' : 'Report $name?', zh ? '轻伴团队会查看，对方不会知道是谁举报的。' : 'We’ll take a look. They won’t be told who reported.', zh ? '举报' : 'Report', () async {
                await s.friends.report(v.id, uid);
                return zh ? '谢谢，轻伴团队会查看。' : 'Thanks. We’ll take a look.';
              });
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(children: [
                SkyAvatar(m['avatar'] as String?, uid: m['user_id'] as String? ?? '', size: 32),
                const SizedBox(width: 12),
                Expanded(child: Text(m['display_name'] as String? ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: pal.label))),
                const Chev(),
              ]),
            ),
          ),
      ]),
    ]);
  }
}

/// After a group is made or joined from a sheet: straight into it.
void Function(String gid) _opener(Store s) => (gid) {
  if (s.friends.enter(gid)) {
    s.friends.poke();
    s.friends.loadBoard(true);
  }
};

class _Rename extends StatefulWidget {
  final Store s;
  final FrView v;
  const _Rename({required this.s, required this.v});
  @override
  State<_Rename> createState() => _RenameState();
}

class _RenameState extends State<_Rename> {
  late final _in = TextEditingController(text: widget.v.name);
  bool busy = false;

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final n = cleanName(_in.text, frGroupNameMax);
    if (!validName(n, frGroupNameMax)) return Toast.show(context, _l(context, 'Add a group name first.', '先给小组起个名字。'));
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.s.friends.rename(widget.v.id, n);
      if (mounted) _nav(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => busy = false);
      _fail(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    SheetHead(_l(context, 'Rename group', '重命名小组')),
    const SizedBox(height: 10),
    _Field(label: _l(context, 'Group name', '小组名称'), ctl: _in, max: frGroupNameMax, k: 'frRenameIn', onDone: _go),
    Opacity(opacity: busy ? .55 : 1, child: Btn(_l(context, 'Save', '保存'), key: const ValueKey('frRenameGo'), onTap: _go)),
  ]);
}


// ---------- the skies of the year (0.133.0) ----------
// Tengbo, 2 Dec 2026: of the three ways to show the other eleven star signs, the sheet (option A) is the one to keep, in
// place of holding the sky. A tap on the sign's name opens it: the year's twelve skies as pages, this month's first, the
// neighbours peeking in at both sides, twelve dots underneath, and one line that says when the sky in view starts. The
// people keep their places as stars in every pattern. The year is a round, so the pages have no end either way.
void frSkiesSheet(BuildContext context, List<SkyStar> people, Sign now) => frSheet(context, (c) => _Skies(people: people, now: now));

class _Skies extends StatefulWidget {
  final List<SkyStar> people;
  final Sign now;
  const _Skies({required this.people, required this.now});
  @override
  State<_Skies> createState() => _SkiesState();
}

class _SkiesState extends State<_Skies> {
  static const _base = 12 * 500, _gap = 12.0;
  PageController? _pc;
  double _frac = 0;
  int _page = _base;

  int get _i => (_page - _base) % 12; // signs after this month's (Dart's % is never negative here)

  @override
  void dispose() {
    _pc?.dispose();
    super.dispose();
  }

  void _to(int page) {
    if (page == _page) return;
    if (MediaQuery.of(context).disableAnimations) {
      _pc!.jumpToPage(page);
    } else {
      _pc!.animateToPage(page, duration: const Duration(milliseconds: 420), curve: const Cubic(.22, 1, .36, 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context);
    final shown = signAfter(widget.now, _i);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(_l(context, 'Skies of the year', '一年的星空'), lede: _l(context, 'Your group, month by month', '你们的小组，一个月一片星空')),
      LayoutBuilder(builder: (context, box) {
        // one sky nearly fills the sheet, with a slice of the one before and the one after at the sides
        final cardW = math.min(322.0, box.maxWidth - 72), cardH = 400 * cardW / 358, frac = (cardW + _gap) / box.maxWidth;
        if (_pc == null || (frac - _frac).abs() > .0005) {
          final old = _pc;
          _frac = frac;
          _pc = PageController(initialPage: _page, viewportFraction: frac);
          if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
        }
        return SizedBox(
          height: cardH,
          child: PageView.builder(
            key: const ValueKey('skies'),
            controller: _pc,
            physics: const BouncingScrollPhysics(),
            onPageChanged: (p) {
              Haptics.play('select');
              setState(() => _page = p);
            },
            itemBuilder: (context, p) {
              final k = (p - _base) % 12, sg = signAfter(widget.now, k), lay = signLayout(sg), n = math.min(widget.people.length, lay.slots.length);
              final name = signName(sg, zh), cap = signCaption(sg, zh);
              return Center(
                child: Semantics(
                  container: true,
                  label: '$name. $cap${k == 0 ? (zh ? '。现在' : '. Now') : ''}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _to(p), // a tap on a sky at the side brings it to the middle
                    child: FrSky(
                      key: ValueKey('sky-${sg.k}'),
                      h: 400,
                      maxW: cardW,
                      card: true,
                      look: 'art',
                      art: lay.fig ? lay.art : null,
                      stars: [
                        for (var j = 0; j < n; j++)
                          SkyStar(uid: widget.people[j].uid, name: widget.people[j].name, avatar: widget.people[j].avatar, disc: widget.people[j].disc, at: lay.slots[j], crown: widget.people[j].crown, streak: widget.people[j].streak),
                      ],
                      seats: lay.slots.sublist(n, math.max(n, frMaxMembers)),
                      title: name,
                      sub: cap,
                      topRight: k == 0 ? _NowPill(_l(context, 'Now', '现在')) : null,
                    ),
                  ),
                ),
              );
            },
          ),
        );
      }),
      const SizedBox(height: 16),
      // twelve dots, this month's first; the one in view is dark
      ExcludeSemantics(
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var j = 0; j < 12; j++)
            AnimatedContainer(
              key: ValueKey('skyDot$j'),
              duration: const Duration(milliseconds: 200),
              width: 6,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(color: j == _i ? pal.label : pal.label3, shape: BoxShape.circle),
            ),
        ]),
      ),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: AnimatedSwitcher(
          duration: Duration(milliseconds: MediaQuery.of(context).disableAnimations ? 0 : 180),
          child: Text(
            signWhen(shown, widget.now, zh),
            key: ValueKey('skyWhen-${shown.k}'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, height: 1.4, color: pal.label2),
          ),
        ),
      ),
      const SizedBox(height: 8),
    ]);
  }
}

/// "Now" on this month's sky: the app's yellow, so it is the one thing that stands out in the row of skies.
class _NowPill extends StatelessWidget {
  final String text;
  const _NowPill(this.text);
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    return Container(
      key: const ValueKey('skyNow'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: pal.tint, borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: TextStyle(fontSize: 12, height: 14 / 12, fontWeight: FontWeight.w700, color: pal.onTint)),
    );
  }
}
