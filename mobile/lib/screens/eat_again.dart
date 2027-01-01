// "Eating again": three short lines on how to start eating after a long fast, in the sheet that opens when the fast
// ends and in "Your last fast" (Tengbo, 2026-12-12, picked "甲 · 摘要里一张卡片" from pictures, after the point that long
// fasts were well guarded on the way in, with the unlock steps and the amber warning, and said nothing on the way out).
//
// Only for a fast that ran 24 hours or more. Never on Today, never a popup or a notification, and it promises nothing:
// what usually sits well, with its source at the foot. None in Care mode (no words about food there) and none for a
// Ramadan or sunna fast (iftar has its own customs, and the app is no authority on them). The same words in Bluemoon
// and 轻伴, in English and 中文.
import 'package:flutter/cupertino.dart';

import '../core/core.dart';
import '../state/store.dart';
import '../ui/icons.dart';
import '../ui/ph.dart';
import '../ui/l10n.dart';
import '../ui/theme.dart';

/// From how many hours a finished fast gets the card: the long fasts (24 h and 36 h), and any fast that ran as long.
const eatAgainFromH = 24.0;

/// Whether [f] gets the card: it is over, ran 24 hours or more, is not a Ramadan or sunna fast, and not in Care mode.
bool eatAgainFor(Store s, Fast f) => f.ended && !s.care && f.plan != 'ramadan' && f.plan != 'sunna' && hours(f) >= eatAgainFromH;

/// The three lines, in English and 中文.
const eatAgainLines = [
  ['Start small: soup, eggs, yoghurt, fruit or rice.', '先少吃一点：汤、鸡蛋、酸奶、水果或米饭。'],
  ['Eat slowly, and wait a while before more.', '慢慢吃，想再吃先等一会儿。'],
  ['Keep fried, very sweet or spicy food and alcohol for later.', '油炸、很甜、很辣的和酒，晚点再说。'],
];

/// After two days or more (custom fasts go to 72 hours since 0.252.0): one more line, and the longer fasts' source.
const eatAgainLongH = 48.0;
const eatAgainLongLine = ['After two days or more, keep the first day to small meals.', '断食两天以上，第一天的每一顿都吃小份。'];

class EatAgainCard extends StatelessWidget {
  /// How long the fast ran, in hours.
  final double h;
  const EatAgainCard({super.key, this.h = 24});

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), z = zh ? 1 : 0;
    String l(String en, String zz) => zh ? zz : en;
    final ink = pal.dark ? pal.tint : const Color(0xFF7A5C00);
    final lines = [...eatAgainLines, if (h >= eatAgainLongH - 0.02) eatAgainLongLine];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Container(
        key: const ValueKey('eatAgain'),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: pal.dark ? pal.tint.withValues(alpha: .16) : const Color(0xFFFFF7D1), shape: BoxShape.circle),
                  child: LineIcon(Ph.cn(Ph.bowl, LineIcon.bowl), size: 18, stroke: 1.8, color: ink),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l('Eating again', '重新开始吃'),
                    style: TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.w600, color: pal.label),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < lines.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 2, top: 8, right: 10),
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(color: pal.label2.withValues(alpha: .5), shape: BoxShape.circle),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        lines[i][z],
                        key: ValueKey('eatLine$i'),
                        style: TextStyle(fontSize: 15, height: 1.4, color: pal.label),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            Text(
              l('General information, not medical advice. After a long fast a big first meal often sits badly. Source: Costa and Golden, GoodRx Health, 2026', '仅为一般知识，不是医疗建议。长时间断食后，第一顿吃太多常常会不舒服。来源：Costa and Golden, GoodRx Health, 2026') +
                  (lines.length > eatAgainLines.length ? l('; Ezpeleta and others, Nutrition Reviews, 2023.', '；Ezpeleta 等，Nutrition Reviews, 2023。') : l('.', '。')),
              key: const ValueKey('eatFoot'),
              style: TextStyle(fontSize: 12, height: 1.35, color: pal.label2),
            ),
          ],
        ),
      ),
    );
  }
}
