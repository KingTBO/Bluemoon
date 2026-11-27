import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart' show AppleLogoPainter;

import '../cloud/cloud.dart';
import '../native/haptics.dart';
import '../state/store.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import '../ui/toast.dart';
import 'me_sheets.dart';

// The account on Me, built like the web app's accountHtml, emailSheet, nameSheet, the Sign out sheet and delAcctSheet
// (js/app.js). Signing in is optional and only backs up and syncs; every feature works without it.
// The iPhone also offers Sign in with Apple, first, as Apple asks of an app that offers Google.

const _personD = 'c 12 9 3.6|M5 20a7 7 0 0 1 14 0';
const userxD = 'M16 20v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2M10 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7ZM17 8l4 4M21 8l-4 4';

bool get appleHere => defaultTargetPlatform == TargetPlatform.iOS;

/// The name on Me: the one the person chose, else the account's first name (Google, or Apple the first time), else none.
String dispName(Store s) => ((s.name ?? '').isNotEmpty ? s.name! : (s.cloud.auth?.name ?? '')).trim();

/// The round picture on the account card: the Google photo when there is one, else the person outline.
class AccountAvatar extends StatelessWidget {
  final String? photo;
  const AccountAvatar({super.key, this.photo});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    final person = Center(child: LineIcon(_personD, size: 40, stroke: 1.6, color: pal.label2));
    final p = photo;
    return Container(
      key: const ValueKey('meAvatar'),
      width: 72,
      height: 72,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
      child: p == null
          ? person
          : Image.network(
              p.replaceAll(RegExp(r'=s\d+(-c)?$'), '=s256-c'),
              fit: BoxFit.cover,
              errorBuilder: (c, e, st) => person, // offline, or the photo is gone: the outline, as the web app does
            ),
    );
  }
}

/// A sign-in button, 52 pt and fully round like the web app's .btn.
class SignInButton extends StatelessWidget {
  final String label;
  final Color bg, fg;
  final Color? border;
  final Widget? icon;
  final FontWeight weight;
  final bool busy;
  final VoidCallback onTap;
  const SignInButton({super.key, required this.label, required this.bg, required this.fg, this.border, this.icon, this.weight = FontWeight.w600, this.busy = false, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: !busy,
    label: label,
    excludeSemantics: true,
    child: Pressable(
      scale: .97,
      onTap: busy ? () {} : onTap,
      child: AnimatedOpacity(
        opacity: busy ? .55 : 1,
        duration: const Duration(milliseconds: 200),
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999), border: border == null ? null : Border.all(color: border!)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[icon!, const SizedBox(width: 10)],
              Flexible(
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 17, fontWeight: weight, color: fg)),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Apple's logo, sized like the Google "G" next to its label.
class AppleLogo extends StatelessWidget {
  final Color color;
  const AppleLogo({super.key, required this.color});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 17,
    height: 20,
    child: Padding(padding: const EdgeInsets.only(bottom: 2), child: CustomPaint(painter: AppleLogoPainter(color: color))),
  );
}

/// Sign in with Apple: Apple's own sheet, then back to Me signed in.
Future<void> appleSignIn(BuildContext context, Store s) async {
  final zh = Lang.of(context);
  Haptics.play('light');
  try {
    final a = await s.cloud.apple();
    if (a != null && context.mounted) Toast.show(context, zh ? '已登录。' : 'Signed in.');
  } catch (e) {
    if (context.mounted) Toast.show(context, zh ? '没能用 Apple 登录，请稍后再试。' : 'Couldn’t sign in with Apple. Try again in a moment.');
  }
}

/// Google: its page opens in an in-app browser and comes back through the app's link.
Future<void> googleSignIn(BuildContext context, Store s) async {
  final zh = Lang.of(context);
  Haptics.play('light');
  final ok = await s.cloud.oauth('google');
  if (!ok && context.mounted) Toast.show(context, zh ? 'Google 登录现在用不了，可以先用邮箱。' : 'Google sign-in isn’t available right now. Email works.');
}

bool _looksLikeEmail(String e) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e);

String _emailErr(CloudError x, bool zh) => (x.status == 429 || RegExp('rate|seconds|too many', caseSensitive: false).hasMatch(x.message))
    ? (zh ? '邮件发得太频繁了，请等一分钟再试。' : 'Too many emails just now. Wait a minute and try again.')
    : x.message == 'offline'
        ? (zh ? '邮件没发出去，请检查网络。' : 'Couldn’t send the email. Check your connection.')
        : (zh ? '邮件没发出去：${x.message}' : 'Couldn’t send the email: ${x.message}');

// ---------- Sign in with email ----------
void emailSheet(BuildContext context, Store s) => showSheet(context, (c) => _Email(s: s));

class _Email extends StatefulWidget {
  final Store s;
  const _Email({required this.s});
  @override
  State<_Email> createState() => _EmailState();
}

class _EmailState extends State<_Email> {
  final _in = TextEditingController();
  bool sent = false, sending = false, _closed = false;
  String err = '';
  static int _cool = 0; // when "Send again" opens (one email a minute), kept across openings like the web app's emCool
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    widget.s.cloud.addListener(_signedIn);
  }

  /// The link was tapped while this sheet was open: it has done its job.
  void _signedIn() {
    if (!widget.s.cloud.signedIn || !mounted || _closed) return;
    _closed = true; // once: the cloud tells again as the backup starts, while this sheet is still sliding away
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    widget.s.cloud.removeListener(_signedIn);
    _tick?.cancel();
    _in.dispose();
    super.dispose();
  }

  int get _left => ((_cool - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();

  void _countDown() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {});
      if (_left <= 0) t.cancel();
    });
  }

  Future<void> _send({bool again = false}) async {
    final zh = Lang.of(context), e = _in.text.trim();
    if (!_looksLikeEmail(e)) {
      Haptics.play('nope');
      return setState(() => err = zh ? '这个邮箱地址看起来不对。' : 'That doesn’t look like an email address.');
    }
    if (again && _left > 0) return;
    setState(() {
      sending = true;
      err = '';
    });
    _cool = DateTime.now().millisecondsSinceEpoch + 60000;
    try {
      await widget.s.cloud.sendLink(e);
      if (!mounted) return;
      setState(() {
        sending = false;
        sent = true;
      });
      _countDown();
      if (again) Toast.show(context, zh ? '已重新发送。' : 'Sent again.');
    } on CloudError catch (x) {
      _cool = 0;
      if (!mounted) return;
      setState(() {
        sending = false;
        err = _emailErr(x, zh);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context);
    String l(String en, String z) => zh ? z : en;
    final errLine = err.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Semantics(liveRegion: true, child: Text(err, key: const ValueKey('emErr'), style: TextStyle(fontSize: 15, height: 1.4, color: pal.red))),
          );
    if (!sent) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHead(l('Sign in with email', '邮箱登录'), lede: l('We’ll email you a sign-in link. Tap it and you’re in. No password to remember.', '我们会给你发一封登录邮件，点里面的链接就能登录，不用记密码。')),
          Group(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    Text(l('Email', '邮箱'), style: TextStyle(fontSize: 17, color: pal.label)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CupertinoTextField(
                        key: const ValueKey('emIn'),
                        controller: _in,
                        autofocus: true,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        enableSuggestions: false,
                        textCapitalization: TextCapitalization.none,
                        autofillHints: const [AutofillHints.email],
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        textAlign: TextAlign.right,
                        placeholder: 'you@example.com',
                        placeholderStyle: TextStyle(fontSize: 17, color: pal.label3),
                        style: TextStyle(fontSize: 17, color: pal.label),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          errLine,
          Btn(sending ? l('Sending…', '发送中…') : l('Send sign-in link', '发送登录链接'), onTap: sending ? null : () => _send()),
          Btn(l('Cancel', '取消'), sec: true, onTap: () => Navigator.of(context).pop()),
        ],
      );
    }
    final left = _left;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('Sign in with email', '邮箱登录')),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: l('Check your email at ', '请查收邮件：')),
                TextSpan(text: _in.text.trim(), style: TextStyle(fontWeight: FontWeight.w600, color: pal.label)),
                TextSpan(text: l('. Tap the sign-in link in it. It can take a minute, and may land in spam.', '。点邮件里的登录链接即可，可能要等一分钟，也可能在垃圾邮件里。')),
              ],
            ),
            key: const ValueKey('emSent'),
            style: TextStyle(fontSize: 15, height: 1.4, color: pal.label2),
          ),
        ),
        Note(l('Open the link on this phone. It opens Lightly and signs you in.', '请在这台手机上打开链接，它会打开轻伴并登录。'), size: 13),
        errLine,
        Btn(
          left > 0 ? l('Send again in $left s', '可再发送：$left 秒') : l('Send again', '再发一次'),
          key: const ValueKey('emResend'),
          sec: true,
          onTap: left > 0 || sending ? null : () => _send(again: true),
        ),
        Btn(l('Use a different email', '换一个邮箱'), sec: true, onTap: () => setState(() {
          sent = false;
          err = '';
        })),
      ],
    );
  }
}

// ---------- Your name ----------
void nameSheet(BuildContext context, Store s) => showSheet(context, (c) => _Name(s: s));

class _Name extends StatefulWidget {
  final Store s;
  const _Name({required this.s});
  @override
  State<_Name> createState() => _NameState();
}

class _NameState extends State<_Name> {
  late final _in = TextEditingController(text: widget.s.name ?? '');

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  void _save() {
    final v = _in.text.trim();
    widget.s.set(() => widget.s.name = v.isEmpty ? null : (v.length > 24 ? v.substring(0, 24) : v));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), a = widget.s.cloud.auth;
    String l(String en, String z) => zh ? z : en;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('Your name', '你的名字')),
        Group(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Text(l('Name', '名字'), style: TextStyle(fontSize: 17, color: pal.label)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CupertinoTextField(
                      key: const ValueKey('nmIn'),
                      controller: _in,
                      autofocus: true,
                      maxLength: 24,
                      autocorrect: false,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.givenName],
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _save(),
                      textAlign: TextAlign.right,
                      placeholder: (a?.name ?? '').isNotEmpty ? a!.name : l('Your name', '你的名字'),
                      placeholderStyle: TextStyle(fontSize: 17, color: pal.label3),
                      style: TextStyle(fontSize: 17, color: pal.label),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if ((a?.email ?? '').isNotEmpty) Note(l('Signed in as ${a?.email}', '登录账号：${a?.email}'), size: 13),
        Btn(l('Save', '保存'), onTap: _save),
      ],
    );
  }
}

// ---------- Sign out ----------
void signOutSheet(BuildContext context, Store s) => showSheet(context, (c) {
  final zh = Lang.of(c);
  String l(String en, String z) => zh ? z : en;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SheetHead(l('Sign out?', '退出登录？'), lede: l('Your fasts stay on this phone and in your account. You can sign back in any time.', '记录会保留在这台手机和你的账号里，随时可以重新登录。')),
      Btn(l('Sign out', '退出登录'), key: const ValueKey('signOutOk'), onTap: () {
        Haptics.play('light');
        s.cloud.signOut();
        Navigator.of(c).pop();
      }),
      Btn(l('Cancel', '取消'), sec: true, onTap: () => Navigator.of(c).pop()),
    ],
  );
});

// ---------- Delete account (as careful as Erase everything: it can't be undone either) ----------
void deleteAccountSheet(BuildContext context, Store s) => showSheet(context, (c) => _DelAcct(s: s));

class _DelAcct extends StatefulWidget {
  final Store s;
  const _DelAcct({required this.s});
  @override
  State<_DelAcct> createState() => _DelAcctState();
}

class _DelAcctState extends State<_DelAcct> {
  String err = '';
  bool going = false;
  int _try = 0; // a fresh hold button after a failed try

  Future<void> _go() async {
    final zh = Lang.of(context), nav = Navigator.of(context), root = nav.context;
    setState(() {
      going = true;
      err = '';
    });
    try {
      await widget.s.cloud.deleteAccount();
      Haptics.play('success');
      nav.pop();
      if (root.mounted) accountGoneSheet(root, widget.s);
    } on CloudError catch (x) {
      if (!mounted) return;
      setState(() {
        going = false;
        _try++;
        err = x.status == 401 || x.status == 400
            ? (zh ? '登录已过期。请退出后重新登录，再试一次。' : 'Your sign-in has expired. Sign out, sign in again, then try again.')
            : (zh ? '没能删除账号，请检查网络后重试。' : 'Couldn’t delete the account. Check your connection and try again.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context);
    String l(String en, String z) => zh ? z : en;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const WarnIcon(),
        ctrHead(context, l('Delete your account?', '删除账号？'), l('Your account, backup and profile picture are deleted for good. This can’t be undone.', '账号、云端备份和头像将被永久删除，无法撤销。')),
        if (err.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Text(err, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, color: pal.red)),
          ),
        Btn(l('Cancel', '取消'), sec: true, onTap: () => Navigator.of(context).pop()),
        if (going)
          Btn(l('Deleting…', '正在删除…'))
        else
          LockedHold(
            key: ValueKey('delGo$_try'),
            label: l('Delete account', '删除账号'),
            ready: l('Hold to delete account', '按住删除账号'),
            color: const Color(0xFFC70012),
            onDone: _go,
          ),
      ],
    );
  }
}

/// The account is gone and this phone is signed out: what happens to the fasts that are still here?
void accountGoneSheet(BuildContext context, Store s) => showSheet(context, (c) {
  final zh = Lang.of(c);
  String l(String en, String z) => zh ? z : en;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ctrHead(c, l('Account deleted', '账号已删除'), l('Keep your fasts on this phone?', '要在这台手机上保留断食记录吗？')),
      Btn(l('Keep on this phone', '保留在手机上'), key: const ValueKey('delKeep'), onTap: () => Navigator.of(c).pop()),
      Btn(l('Erase from this phone', '从手机上清除'), sec: true, onTap: () {
        Navigator.of(c).pop();
        s.erase();
      }),
    ],
  );
});
