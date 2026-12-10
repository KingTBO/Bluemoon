// The fasting plans (js/core.js, section "plans").
import 'edition.dart';

class Plan {
  final String id, name, zh;
  final int fast, eat;
  final bool top, def, long, custom;
  const Plan(
    this.id,
    this.name,
    this.zh,
    this.fast,
    this.eat, {
    this.top = false,
    this.def = false,
    this.long = false,
    this.custom = false,
  });
}

const plans = <Plan>[
  Plan('13', 'Sunrise', '日出', 13, 11, top: true),
  Plan('16', 'Classic', '经典', 16, 8, top: true, def: true),
  Plan('18', 'Steady', '稳健', 18, 6, top: true),
  Plan('20', 'Warrior', '勇士', 20, 4, top: true),
  Plan('23', 'One meal', '一餐', 23, 1),
  Plan('24', '24 hours', '24 小时', 24, 0, long: true),
  Plan('36', '36 hours', '36 小时', 36, 0, long: true),
  Plan('custom', 'Custom', '自定义', 16, 8, custom: true),
];

/// Custom goes down to 10 hours for everyone, so a beginner can start gentler than 13:11.
const customMin = 10;

double _jsRound(double x) => (x + 0.5).floorToDouble(); // Math.round

Plan planById(String id, [num? custom]) {
  for (final p in plans) {
    if (p.id == id) {
      if (p.custom) {
        final c = (custom == null || custom == 0 || custom.isNaN) ? 16.0 : custom.toDouble(); // custom||16
        final f = _jsRound(c).clamp(customMin.toDouble(), 23.0).toInt();
        return Plan('custom', p.name, p.zh, f, 24 - f, custom: true);
      }
      return p;
    }
  }
  return plans[1];
}

/// A daily plan's hours as people name it: 16:8, but 16+8 in 轻伴, the way plans are written in China
/// (Tengbo, 2026-12-10, picked "only in 轻伴": Bluemoon's 中文 keeps 16:8).
String ratio(int fast, int eat) => '$fast${isChina ? '+' : ':'}$eat';

String planLabel(Plan p) => p.long ? '${p.fast}h' : ratio(p.fast, p.eat);
