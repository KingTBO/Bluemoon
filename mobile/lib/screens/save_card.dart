// The offer to sign in and back up, for someone signed out (Tengbo, 2026-12-08: picked "B · After the first finished
// fast" from pictures, https://claude.ai/artifact/8hyaGpiEupbNSShmFpsUf6). Signing in stays optional, setup never
// asks for it, and everything works without it: the offer comes once a fast is worth keeping.
//
// A small white card in the sheet that opens when a fast ends ("Fast saved") and, for that same fast, in "Your last
// fast". It is made after the first fast that reaches its goal and once more on a fast that ends a week later, then
// never again: sign-in stays in Me. Its ✕ ends it for good. The rules are Store.saveAskDue / saveAskOn.
import 'package:flutter/cupertino.dart';

import '../native/haptics.dart';
import '../state/store.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import 'friends_sheets.dart' show frSignInSheet;

class SaveCard extends StatefulWidget {
  final Store s;

  /// true when this is the second offer, a week on: it speaks of all the fasts, not this one.
  final bool again;
  const SaveCard({super.key, required this.s, this.again = false});
  @override
  State<SaveCard> createState() => _SaveCardState();
}

class _SaveCardState extends State<SaveCard> {
  bool gone = false;

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), s = widget.s;
    String l(String en, String z) => zh ? z : en;
    final reduce = MediaQuery.of(context).disableAnimations;
    final card = Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Container(
        key: const ValueKey('saveCard'),
        decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 52, 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.again ? l('Keep your fasts safe', '把断食记录存好') : l('Keep this fast safe', '把这次断食存好'),
                    style: TextStyle(fontSize: 17, height: 1.25, fontWeight: FontWeight.w600, letterSpacing: zh ? 0 : -.2, color: pal.label),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    l('Sign in and your fasts are backed up, also for a new phone.', '登录后，断食记录会备份，换手机也带得走。'),
                    style: TextStyle(fontSize: 14.5, height: 1.35, color: pal.label2),
                  ),
                  // the link is the card's one action; 44 pt tall to tap
                  Pressable(
                    key: const ValueKey('saveSignIn'),
                    scale: .97,
                    onTap: () {
                      final ctx = Navigator.of(context).context;
                      Navigator.of(context).pop();
                      frSignInSheet(ctx, s, save: true);
                    },
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44, minWidth: 88),
                      alignment: Alignment.centerLeft,
                      child: Text(
                        l('Sign in', '登录'),
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: pal.link),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 0,
              top: 0,
              child: Semantics(
                button: true,
                label: l('Don’t show this again', '不再显示'),
                child: GestureDetector(
                  key: const ValueKey('saveOff'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Haptics.play('select');
                    s.saveAskOff();
                    setState(() => gone = true);
                  },
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
                        child: ExcludeSemantics(child: LineIcon(LineIcon.close, size: 13, stroke: 2, color: pal.label2)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    // the ✕ folds the card away; Reduce Motion takes it away at once
    return AnimatedSize(
      duration: reduce ? Duration.zero : const Duration(milliseconds: 280),
      curve: const Cubic(.16, 1, .3, 1),
      alignment: Alignment.topCenter,
      child: gone ? const SizedBox(width: double.infinity) : AnimatedOpacity(opacity: gone ? 0 : 1, duration: const Duration(milliseconds: 150), child: card),
    );
  }
}
