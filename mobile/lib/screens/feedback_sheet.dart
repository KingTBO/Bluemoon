import 'package:flutter/cupertino.dart';

import '../brand/brand.g.dart';
import '../core/feedback.dart';
import '../native/device.dart';
import '../native/haptics.dart';
import '../state/store.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import '../ui/toast.dart';
import '../ui/version.dart';

// Send feedback (0.182.0, Tengbo picked "Form in Me, saved in our database" from a card, then OK'd the drawn screens,
// 2026-12-09): a row at the top of Me > About opens this short form. A bug, an idea or anything else; the words, the app
// version, the phone model and the language go to our own server (Bluemoon: Supabase, posted on to the team's Slack;
// 轻伴: the Hangzhou server, so it stays in China). Never fasts, weight, health answers, the city or the account.
// Works signed out. Shape and limits: lib/core/feedback.dart.

/// A speech bubble for the Me row.
const feedbackD = 'M4 5h16v11H9l-5 4V5ZM8 9.5h8M8 12.5h5';

void feedbackSheet(BuildContext context, Store s) => showSheet(context, (c) => FeedbackForm(s: s));

class FeedbackForm extends StatefulWidget {
  final Store s;
  const FeedbackForm({super.key, required this.s});
  @override
  State<FeedbackForm> createState() => _FeedbackFormState();
}

class _FeedbackFormState extends State<FeedbackForm> {
  int _kind = 0; // feedbackKinds: 0 bug, 1 idea, 2 other
  bool _busy = false;
  late final _in = TextEditingController()..addListener(() => setState(() {}));

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  Future<void> _send(bool zh) async {
    if (_busy || !feedbackOk(_in.text)) return;
    setState(() => _busy = true);
    Haptics.play('light');
    final body = feedbackBody(kind: _kind, text: _in.text, app: appVersion, device: await Device.model(), zh: zh);
    try {
      await widget.s.cloud.sendFeedback(body);
    } catch (_) {
      // offline or the server said no: the words stay in the box so nothing is lost
      if (!mounted) return;
      setState(() => _busy = false);
      Toast.show(context, zh ? '没能发送，请检查网络后再试。' : 'Couldn’t send. Check your connection and try again.');
      return;
    }
    if (!mounted) return;
    Haptics.play('success');
    final nav = Navigator.of(context);
    nav.pop();
    Toast.show(nav.context, zh ? '已发送，谢谢你。' : 'Sent. Thank you.');
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context);
    String l(String en, String z) => zh ? z : en;
    final hint = switch (_kind) {
      0 => l('What happened, and what did you expect?', '发生了什么？你本来希望怎样？'),
      1 => l('What would make ${Brand.nameEn} better for you?', '怎样能让${Brand.nameZh}更好用？'),
      _ => l('Anything you want to tell the team.', '想对团队说的任何话。'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('Send feedback', '意见反馈'), lede: l('The team reads every message.', '团队会认真看每一条。')),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Seg(
            key: const ValueKey('fbKind'),
            labels: [l('Bug', '问题'), l('Idea', '建议'), l('Other', '其他')],
            selected: _kind,
            onTap: (i) => setState(() => _kind = i),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: CupertinoTextField(
            key: const ValueKey('fbIn'),
            controller: _in,
            enabled: !_busy,
            minLines: 5,
            maxLines: 8,
            maxLength: feedbackMax,
            textCapitalization: TextCapitalization.sentences,
            placeholder: hint,
            placeholderStyle: TextStyle(fontSize: 17, height: 1.35, color: pal.label3),
            style: TextStyle(fontSize: 17, height: 1.35, color: pal.label),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
          ),
        ),
        Note(l('Sent with the app version, phone model and language. Never your fasts or health details.', '会附上应用版本、手机型号和语言，不会附上你的断食记录或健康信息。'), size: 13),
        Btn(
          _busy ? l('Sending…', '正在发送…') : l('Send', '发送'),
          key: const ValueKey('fbSend'),
          onTap: feedbackOk(_in.text) && !_busy ? () => _send(zh) : null,
        ),
      ],
    );
  }
}
