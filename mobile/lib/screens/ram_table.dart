// Ramadan's family table (0.190.0, step 6 of 7; Tengbo picked "A · Lanterns", 2026-12-09). In Ramadan mode a group's
// sky becomes a night of lanterns, one per person, each lit at that person's own iftar. The rows say one word each
// (Fasting, Iftar done, Resting today), Cheer shows only in a friend's last two hours, and a parent can add child seats:
// a child with no phone or account, kept on the parent's phone, shown with a nickname and today's word only.
import 'package:flutter/cupertino.dart';

import '../core/friends.dart';
import '../native/haptics.dart';
import '../state/friends.dart' show Friends;
import '../state/ram.dart';
import '../state/store.dart';
import '../ui/fmt.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import 'friends_sky.dart' show LampPainter;

/// The board's caption in Ramadan: "Ramadan · day 13", and on the odd nights of the last ten a small star for tonight.
({String title, String sub}) ramTableCaption(Store s, int now, bool zh) {
  final se = s.ramSeasonNow(now);
  if (se == null) return (title: zh ? '斋月' : 'Ramadan', sub: zh ? '每盏灯在那个人开斋时亮起' : 'Each lamp lights at that person’s own iftar');
  final night = se.n + 1;
  final odd = night >= 21 && night <= 29 && night.isOdd;
  return (
    title: zh ? '斋月 · 第 ${se.n} 天' : 'Ramadan · day ${se.n}',
    sub: odd ? (zh ? '✦ 今晚是第 $night 夜' : '✦ Tonight is night $night') : (zh ? '每盏灯在那个人开斋时亮起' : 'Each lamp lights at that person’s own iftar'),
  );
}

/// Your own row's line in Ramadan: the word, and while you fast your own iftar time (only you see it).
String ramMyWord(Store s, Map row, int now, bool zh) {
  final w = frRamWord(row, zh);
  if (row['status'] == 'fasting' && frIsRam(row)) return '$w · ${zh ? '${clockMs(s.ramTimesAt(now).iftar)} 开斋' : 'iftar ${clockMs(s.ramTimesAt(now).iftar)}'}';
  return w;
}

/// A small lantern for a row's right edge, in place of the disc.
class RowLamp extends StatelessWidget {
  final Map row;
  final double size;
  const RowLamp({super.key, required this.row, this.size = 32});
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Center(child: CustomPaint(size: Size(size * .72, size * .8), painter: LampPainter(lit: frLit(row), rest: row['status'] == 'resting', dash: Palette.of(context).label3))),
  );
}

/// A child's row under the parent's: a small lantern, the nickname, today's word. Your own children open their sheet.
class KidRow extends StatelessWidget {
  final String name, word;
  final bool lit;
  final VoidCallback? onTap;
  const KidRow({super.key, required this.name, required this.word, this.lit = false, this.onTap});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context);
    final row = Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.fromLTRB(42, 6, 16, 6),
      child: Row(children: [
        SizedBox(width: 26, height: 30, child: Center(child: CustomPaint(size: const Size(18, 22), painter: LampPainter(lit: lit, rest: word == 'none', dash: pal.label3)))),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: pal.label)),
            Text(frKidWord(word, zh), style: TextStyle(fontSize: 13, color: word.isEmpty ? pal.link : pal.label2)),
          ]),
        ),
        if (onTap != null) Text(zh ? '修改' : 'Change', style: TextStyle(fontSize: 15, color: pal.label2)),
      ]),
    );
    final said = Semantics(label: '$name, ${frKidWord(word, zh)}', button: onTap != null, excludeSemantics: true, child: row);
    return onTap == null ? said : Pressable(onTap: onTap!, haptic: 'light', child: said);
  }
}

/// Add a child seat, or change one: the nickname, and today's word.
void ramKidSheet(BuildContext context, Store s, {String? id}) {
  final now0 = Friends.clock();
  final k = id == null ? null : s.ramKids.where((x) => x['id'] == id).firstOrNull;
  final ctl = TextEditingController(text: k?['n'] ?? '');
  var word = k == null ? 'full' : s.ramKidWord(k, now0);
  showSheet(
    context,
    (c) => StatefulBuilder(
      builder: (c, set) {
        final zh = Lang.of(c), pal = Palette.of(c);
        String l(String en, String z) => zh ? z : en;
        const words = ['full', 'half', 'none'];
        void save() {
          final now = Friends.clock();
          if (cleanName(ctl.text, 20).isEmpty) return;
          Haptics.play('select');
          if (k == null) {
            s.ramKidAdd(ctl.text, word.isEmpty ? 'full' : word, now);
          } else {
            s.ramKidSet(k['id']!, now, name: ctl.text, word: word.isEmpty ? null : word);
          }
          Navigator.of(c).pop();
        }

        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SheetHead(
            k == null ? l('Add a child', '添加孩子') : (k['n'] ?? ''),
            lede: l('For a child without a phone. The seat lives on your phone; your groups see only the nickname and today’s word.', '给没有手机的孩子。这个座位留在你的手机上，小组只看到昵称和今天的状态。'),
          ),
          Group(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(children: [
                Expanded(child: Text(l('Nickname', '昵称'), style: TextStyle(fontSize: 17, color: pal.label))),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: CupertinoTextField(
                    key: const ValueKey('kidName'),
                    controller: ctl,
                    autofocus: ctl.text.isEmpty,
                    maxLength: 20,
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => set(() {}),
                    textAlign: TextAlign.right,
                    placeholder: l('Noor', '小禾'),
                    placeholderStyle: TextStyle(fontSize: 17, color: pal.label3),
                    style: TextStyle(fontSize: 17, color: pal.label),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ]),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 0, 32, 6),
            child: Text(l('Today', '今天'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: pal.label2)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Seg(
              key: const ValueKey('kidWord'),
              labels: [for (final w in words) frKidWord(w, zh)],
              selected: word.isEmpty ? null : words.indexOf(word),
              onTap: (i) {
                Haptics.play('select');
                set(() => word = words[i]);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 0, 32, 16),
            child: Text(
              l('A half day is a practice fast that ends early. Mark it again each day.', '半天是提前结束的练习斋戒。每天重新标记一次。'),
              style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2),
            ),
          ),
          Btn(l('Save', '保存'), key: const ValueKey('kidSave'), onTap: cleanName(ctl.text, 20).isEmpty ? null : save),
          if (k != null)
            Btn(l('Remove seat', '移除座位'), key: const ValueKey('kidDrop'), quiet: true, onTap: () {
              Haptics.play('light');
              s.ramKidDrop(k['id']!);
              Navigator.of(c).pop();
            }),
        ]);
      },
    ),
  );
}
