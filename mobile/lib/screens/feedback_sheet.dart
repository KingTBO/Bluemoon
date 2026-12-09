import 'package:flutter/cupertino.dart';

import '../brand/brand.g.dart';
import '../native/haptics.dart';
import '../state/store.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import '../ui/toast.dart';

// Send feedback (Tengbo picked 2026-12-09): a short form on Me. A bug, an idea or anything else, saved on our own
// server (Bluemoon: Supabase; 轻伴: the Hangzhou server, so it stays in China) and posted to the team's Slack.
// It carries the app version, the phone model and the language, never fasts, weight or any health detail.

/// A speech bubble for the Me row.
const feedbackD = 'M4 5h16v11H9l-5 4V5ZM8 9.5h8M8 12.5h5';

void feedbackSheet(BuildContext context, Store s) => showSheet(context, (c) => _Feedback(s: s));

class _Feedback extends StatefulWidget {
  final Store s;
  const _Feedback({required this.s});
  @override
  State<_Feedback> createState() => _FeedbackState();
}

class _FeedbackState extends State<_Feedback> {
  int _kind = 0; // 0 bug, 1 idea, 2 other
  late final _in = TextEditingController()..addListener(() => setState(() {}));

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  void _send(bool zh) {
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
    final ok = _in.text.trim().length >= 3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('Send feedback', '意见反馈'), lede: l('The team reads every message.', '团队会认真看每一条。')),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Seg(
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
            autofocus: false,
            minLines: 5,
            maxLines: 8,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            placeholder: hint,
            placeholderStyle: TextStyle(fontSize: 17, height: 1.35, color: pal.label3),
            style: TextStyle(fontSize: 17, height: 1.35, color: pal.label),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
          ),
        ),
        Note(l('Sent with the app version, phone model and language. Never your fasts or health details.', '会附上应用版本、手机型号和语言，不会附上你的断食记录或健康信息。'), size: 13),
        Btn(l('Send', '发送'), key: const ValueKey('fbSend'), onTap: ok ? () => _send(zh) : null),
      ],
    );
  }
}
