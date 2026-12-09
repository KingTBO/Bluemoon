import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import '../cloud/cloud.dart';
import '../cn/one_tap.dart';
import '../core/edition.dart';
import '../core/friends.dart' show frBase;
import '../native/haptics.dart';
import '../state/store.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import 'me.dart' show openPage;

// Sign in with a phone number, the China edition's way in (lib/core/edition.dart). Tengbo picked "A · Number in the
// sheet" from pictures on 5 Dec 2026 (/mnt/project-files/fasting-app/china/phone-sign-in-options.png): the Sign in sheet
// has the number; the 6-digit code then takes the number's place in the same sheet and signs in on its own at the sixth
// digit. The phone number is the only way in (Tengbo, 7 Dec 2026, took Sign in with Apple out of 轻伴).
//
// Chinese stores want an agreement tick before any sign-in, never ticked for the person, so the code waits for it.
// Numbers are +86 only: Alibaba's texts reach mainland numbers only.

/// [lede] is the line under "Sign in": what an account is for, from where the sheet opened.
///
/// 本机号码一键登录 first (Tengbo picked "A · 弹窗里一键登录", 7 Dec 2026; lib/cn/one_tap.dart): where the phone's own
/// number can be read, the carrier's sheet shows it with 本机号码一键登录; 其他手机号登录, a phone without one-tap, or a
/// one-tap that fails at the server all come to this sheet with the number and a text code.
Future<void> phoneSignInSheet(BuildContext context, Store s, {required Say lede}) async {
  var why = '';
  var failed = false;
  if (isChina && CloudCfg.ready) {
    final zh = Lang.of(context);
    final r = await oneTap.run(OneTapLook(
      title: zh ? '登录' : 'Sign in',
      button: zh ? '本机号码一键登录' : 'Sign in with this number',
      other: zh ? '其他手机号登录' : 'Use another number',
      agreeBefore: zh ? '我已阅读并同意' : 'I have read and agree to ',
      terms: zh ? '《用户协议》' : 'Terms',
      termsUrl: '${frBase}terms/?lang=${zh ? 'zh' : 'en'}',
      privacy: zh ? '《隐私政策》' : 'Privacy Policy',
      privacyUrl: '${frBase}privacy/?lang=${zh ? 'zh' : 'en'}',
      mustAgree: zh ? '请阅读并同意协议' : 'Please read and agree',
      agreeLead: zh ? '登录即表示你已阅读并同意' : 'By signing in you agree to ',
      agreeGo: zh ? '同意并登录' : 'Agree and sign in',
      width: MediaQuery.sizeOf(context).width,
      bottom: MediaQuery.viewPaddingOf(context).bottom,
      lede: zh ? lede.$2 : lede.$1,
      dark: Palette.of(context).dark,
    ));
    if (r.end == OneTapEnd.cancel) return;
    why = r.why;
    if (r.end == OneTapEnd.token) {
      // The carrier's sheet closes itself once it has the token; the server then needs a moment (Alibaba turns the
      // token into the number, the account opens, its records arrive). Say so, or the welcome just sits there.
      final wait = context.mounted ? _signingIn(context, zh) : null;
      try {
        await s.cloud.oneTapSignIn(r.token).timeout(const Duration(seconds: 15));
      } on CloudError catch (x) {
        why = 'server ${x.status ?? 'no answer'} ${x.message}';
      } on TimeoutException {
        why = 'server slow (15 s)';
      } catch (x) {
        why = 'app $x';
      } finally {
        wait?.remove();
      }
      await oneTap.close();
      // signed in is signed in, whatever came after it (a slow first sync must not send the person to a text code)
      if (s.cloud.signedIn) return Haptics.play('success');
      failed = true; // Alibaba or the server said no: the text code, and a line that says why this sheet came up
    } else {
      await oneTap.close();
    }
  }
  if (!context.mounted) return;
  if (failed) lede = ('One-tap sign-in didn’t work this time. Use a text code instead.', '一键登录这次没有成功，请用短信验证码登录。');
  await showSheet(context, (c) => PhoneSignIn(s: s, lede: lede, note: oneTapDiag ? why : ''));
}

/// "Signing in…" over the welcome while the server signs the one-tap number in. Taps wait behind it.
OverlayEntry _signingIn(BuildContext context, bool zh) {
  final pal = Palette.of(context);
  final e = OverlayEntry(
    builder: (_) => AbsorbPointer(
      child: Center(
        child: Semantics(
          liveRegion: true,
          container: true,
          child: Container(
            key: const ValueKey('oneTapWait'),
            padding: const EdgeInsets.fromLTRB(18, 14, 22, 14),
            decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const CupertinoActivityIndicator(),
              const SizedBox(width: 12),
              Text(zh ? '正在登录…' : 'Signing in…', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: pal.label, decoration: TextDecoration.none)),
            ]),
          ),
        ),
      ),
    ),
  );
  Overlay.of(context, rootOverlay: true).insert(e);
  return e;
}

class PhoneSignIn extends StatefulWidget {
  final Store s;
  final Say lede;

  /// Test builds only: why one-tap didn't come up (see [oneTapDiag]), in small grey letters under the agreement.
  final String note;
  const PhoneSignIn({super.key, required this.s, required this.lede, this.note = ''});
  @override
  State<PhoneSignIn> createState() => _PhoneSignInState();
}

class _PhoneSignInState extends State<PhoneSignIn> {
  final _num = TextEditingController(), _code = TextEditingController();
  final _codeFocus = FocusNode();
  bool agreed = false, sent = false, busy = false, _closed = false;
  String err = '', phone = '';
  /// When "Send again" opens: one text a minute, kept across openings like the email sheet's.
  static int _cool = 0;
  Timer? _tick;

  Cloud get cloud => widget.s.cloud;

  @override
  void dispose() {
    _tick?.cancel();
    _num.dispose();
    _code.dispose();
    _codeFocus.dispose();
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

  String _l(String en, String zh) => Lang.of(context) ? zh : en;

  void _say(Say w) => setState(() => err = Lang.of(context) ? w.$2 : w.$1);

  bool _mustAgree() {
    if (agreed) return false;
    Haptics.play('nope');
    setState(() => err = _l('Tick the box to agree to the Terms and the Privacy Policy first.', '请先勾选同意《用户协议》和《隐私政策》。'));
    return true;
  }

  Future<void> _send({bool again = false}) async {
    if (_mustAgree()) return;
    final p = cnPhone(_num.text);
    if (p == null) {
      Haptics.play('nope');
      return setState(() => err = _l('Enter an 11-digit mainland China mobile number.', '请输入 11 位中国大陆手机号。'));
    }
    if (again && _left > 0) return;
    setState(() {
      busy = true;
      err = '';
    });
    _cool = DateTime.now().millisecondsSinceEpoch + 60000;
    try {
      if (!CloudCfg.ready) throw const CloudError('no server', 503);
      await cloud.sendPhoneCode(p);
      if (!mounted) return;
      Haptics.play('light');
      setState(() {
        busy = false;
        sent = true;
        phone = p;
        _code.clear();
      });
      _countDown();
      _codeFocus.requestFocus();
    } on CloudError catch (x) {
      _cool = 0;
      if (!mounted) return;
      busy = false;
      _say(Cloud.phoneSay(x));
    }
  }

  Future<void> _verify() async {
    if (busy) return;
    setState(() {
      busy = true;
      err = '';
    });
    try {
      await cloud.verifyPhoneCode(phone, _code.text);
      if (!mounted || _closed) return;
      _closed = true;
      Haptics.play('success');
      if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
    } on CloudError catch (x) {
      if (!mounted) return;
      Haptics.play('nope');
      busy = false;
      _code.clear();
      _say(Cloud.phoneSay(x));
      _codeFocus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
    layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, ?cur]),
    child: sent ? _codeStep(context) : _numberStep(context),
  );

  Widget _errLine(Palette pal) => err.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Semantics(liveRegion: true, child: Text(err, key: const ValueKey('phErr'), style: TextStyle(fontSize: 15, height: 1.4, color: pal.red))),
        );

  // ---------- 1 · the number ----------
  Widget _numberStep(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context);
    final ok = cnPhone(_num.text) != null;
    return Column(
      key: const ValueKey('phNumberStep'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(
          _l('Sign in', '登录'),
          lede: _l(widget.lede.$1, widget.lede.$2),
        ),
        Container(
          key: const ValueKey('phField'),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          height: 52,
          padding: const EdgeInsets.only(left: 16),
          decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(12)),
          child: Row(
            children: [
              Text('+86', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: pal.label)),
              const SizedBox(width: 12),
              Container(width: .5, height: 24, color: pal.separator),
              Expanded(
                child: CupertinoTextField(
                  key: const ValueKey('phIn'),
                  controller: _num,
                  autofocus: true,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumberNational],
                  inputFormatters: [_Groups()],
                  textInputAction: TextInputAction.send,
                  onChanged: (_) => setState(() => err = ''),
                  onSubmitted: (_) => _send(),
                  placeholder: zh ? '手机号' : 'Mobile number',
                  placeholderStyle: TextStyle(fontSize: 17, color: pal.label3),
                  style: TextStyle(fontSize: 17, color: pal.label, letterSpacing: .3),
                  cursorColor: pal.tint,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  decoration: null,
                ),
              ),
            ],
          ),
        ),
        _errLine(pal),
        Opacity(
          opacity: ok ? 1 : .5,
          child: Btn(busy ? _l('Sending…', '发送中…') : _l('Get code', '获取验证码'), key: const ValueKey('phSend'), onTap: busy ? null : () => _send()),
        ),
        _Agree(on: agreed, onTap: () => setState(() {
          agreed = !agreed;
          if (agreed) err = '';
          Haptics.play('light');
        })),
        if (widget.note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
            child: Text('一键登录 · ${widget.note}', key: const ValueKey('phOneTapNote'), style: TextStyle(fontSize: 12, height: 1.35, color: pal.label3)),
          ),
        const SizedBox(height: 6),
      ],
    );
  }

  // ---------- 2 · the code ----------
  Widget _codeStep(BuildContext context) {
    final pal = Palette.of(context);
    final left = _left, shown = '+86 ${cnPhoneGroups(phone.substring(3))}';
    return Column(
      key: const ValueKey('phCodeStep'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(_l('Enter the code', '输入验证码')),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: _l('Sent to ', '已发送到 ')),
              TextSpan(text: shown, style: TextStyle(fontWeight: FontWeight.w600, color: pal.label)),
              const TextSpan(text: '  '),
              TextSpan(
                text: _l('Change number', '改号码'),
                style: TextStyle(color: pal.link, fontWeight: FontWeight.w500),
                recognizer: TapGestureRecognizer()..onTap = () => setState(() {
                  sent = false;
                  err = '';
                }),
              ),
            ]),
            key: const ValueKey('phSentTo'),
            style: TextStyle(fontSize: 15, height: 1.4, color: pal.label2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: _CodeBoxes(controller: _code, focus: _codeFocus, busy: busy, onChanged: (v) {
            if (err.isNotEmpty) setState(() => err = '');
            if (v.length == 6) _verify();
          }),
        ),
        _errLine(pal),
        Btn(
          busy
              ? _l('Signing in…', '正在登录…')
              : left > 0
                  ? _l('Send again in $left s', '$left 秒后可重新发送')
                  : _l('Send again', '重新发送'),
          key: const ValueKey('phResend'),
          sec: true,
          onTap: busy || left > 0 ? null : () => _send(again: true),
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}

/// Digits only, 11 at most, shown 3-4-4 (138 0013 8000). A pasted +86 number loses its prefix.
class _Groups extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue now) {
    var d = now.text.replaceAll(RegExp(r'\D'), '');
    if (d.length > 11 && (d.startsWith('86') || d.startsWith('0086'))) d = d.substring(d.startsWith('0086') ? 4 : 2);
    final t = cnPhoneGroups(d);
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}

/// "I have read and agree to the Terms and the Privacy Policy", with a round tick. Never ticked for the person.
class _Agree extends StatelessWidget {
  final bool on;
  final VoidCallback onTap;
  const _Agree({required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context);
    final link = TextStyle(color: pal.link, fontWeight: FontWeight.w500);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 16, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            checked: on,
            button: true,
            label: zh ? '同意用户协议和隐私政策' : 'Agree to the Terms and the Privacy Policy',
            excludeSemantics: true,
            child: GestureDetector(
              key: const ValueKey('phAgree'),
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: on ? pal.tint : null,
                      border: on ? null : Border.all(color: pal.label3, width: 1.5),
                    ),
                    child: on ? Center(child: LineIcon(LineIcon.check, size: 14, stroke: 2.6, color: pal.onTint)) : null,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: zh ? '我已阅读并同意' : 'I have read and agree to the ', recognizer: TapGestureRecognizer()..onTap = onTap),
                  TextSpan(text: zh ? '《用户协议》' : 'Terms', style: link, recognizer: TapGestureRecognizer()..onTap = () => openPage('terms', zh)),
                  TextSpan(text: zh ? '和' : ' and the ', recognizer: TapGestureRecognizer()..onTap = onTap),
                  TextSpan(text: zh ? '《隐私政策》' : 'Privacy Policy', style: link, recognizer: TapGestureRecognizer()..onTap = () => openPage('privacy', zh)),
                  if (!zh) TextSpan(text: '.', recognizer: TapGestureRecognizer()..onTap = onTap),
                ]),
                style: TextStyle(fontSize: 13, height: 1.45, color: pal.label2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Six boxes over one hidden field, so the phone's keyboard, paste and the code from the text (iPhone's suggestion
/// above the keyboard, Android's autofill) all work as in any field. The box being typed in has a yellow ring.
class _CodeBoxes extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focus;
  final bool busy;
  final ValueChanged<String> onChanged;
  const _CodeBoxes({required this.controller, required this.focus, required this.busy, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    return Semantics(
      label: Lang.of(context) ? '6 位验证码' : '6-digit code',
      textField: true,
      child: GestureDetector(
        onTap: focus.requestFocus,
        child: Stack(
          children: [
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (c, v, _) => ListenableBuilder(
                listenable: focus,
                builder: (c, _) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 6; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Flexible(
                        child: AnimatedOpacity(
                          opacity: busy ? .5 : 1,
                          duration: const Duration(milliseconds: 150),
                          child: Container(
                            key: ValueKey('phBox$i'),
                            constraints: const BoxConstraints(maxWidth: 48),
                            height: 56,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: pal.fill,
                              borderRadius: BorderRadius.circular(12),
                              border: focus.hasFocus && !busy && i == v.text.length.clamp(0, 5) ? Border.all(color: pal.tint, width: 1.5) : null,
                            ),
                            child: Text(i < v.text.length ? v.text[i] : '', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: pal.label)),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                child: CupertinoTextField(
                  key: const ValueKey('phCode'),
                  controller: controller,
                  focusNode: focus,
                  autofocus: true,
                  readOnly: busy,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                  onChanged: onChanged,
                  showCursor: false,
                  enableInteractiveSelection: false,
                  decoration: null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
