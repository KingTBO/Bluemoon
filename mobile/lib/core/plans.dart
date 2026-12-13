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

  /// A goal of 24 hours or more: the 24 h and 36 h plans, and Custom past 23 hours (0.252.0). Such a fast starts only
  /// from Today, after its check, never from the Lock Screen or a widget.
  bool get longGoal => long || fast >= 24;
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

/// And up to 72 hours, for someone who has finished a fast of 36 hours (Tengbo picked "乙 · 自定义最长到 72 小时",
/// 2026-12-13); who may go how far, and when, is customMaxNow in fasts.dart. The frozen web app stops at 23.
const customLong = 72;

/// Under 12 hours, one calm line under the custom wheel (Tengbo 2026-12-13: a fast under 12 hours does little). It says
/// what happens, not that the fast is worthless: the switch to burning fat starts 12 to 36 hours after the last meal
/// (Anton and others, Obesity, 2018), which is also when "Your body now" says fat burning speeds up. Never in Care mode,
/// whose gentle start is 10 hours, and never on Today.
/// Shown under the wheel in the plan sheet and in setup.
const shortUnder = 12;
const shortLine = [
  'Under 12 hours is close to a normal night between dinner and breakfast. Most of the body’s changes start after about 12 hours.',
  '12 小时以内，和平时晚饭到早饭的间隔差不多。身体的大多数变化，大约 12 小时后才开始。',
];

double _jsRound(double x) => (x + 0.5).floorToDouble(); // Math.round

/// [cap] is how far a custom number may go: 72 hours here, 23 in the frozen web app (core_parity_test passes 23).
Plan planById(String id, [num? custom, int cap = customLong]) {
  for (final p in plans) {
    if (p.id == id) {
      if (p.custom) {
        final c = (custom == null || custom == 0 || custom.isNaN) ? 16.0 : custom.toDouble(); // custom||16
        final f = _jsRound(c).clamp(customMin.toDouble(), cap.toDouble()).toInt();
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

String planLabel(Plan p) => p.long || p.eat <= 0 ? '${p.fast}h' : ratio(p.fast, p.eat);
