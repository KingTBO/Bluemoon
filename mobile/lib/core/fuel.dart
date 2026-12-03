// Pictures for "Your body now": where the body's energy comes from as a fast goes on, and where the stages sit on a fast.
// Dart only (the web app is frozen and never drew these). Drawn, not measured: see fuelAt.
import 'dart:math' as math;

import 'sun.dart';

/// A rough picture of where the body's energy comes from, by hours since the last meal: the meal itself, sugar (what
/// the liver stored, and what the body makes), and fat. Three shares that add up to 1.
///
/// These are smooth curves, the same for everyone, drawn through the few points measured in people: a meal is mostly
/// absorbed within 4 to 6 hours; fat never starts at a set hour but its share keeps growing, to about half of resting
/// energy after a night without food, about 0.6 at 20 hours and about 0.75 at 44 hours (from breath measurements in
/// Browning et al., J. Lipid Res., 2012: respiratory quotient 0.81 and 0.77). They measure nothing in this person, so
/// the sheet says so, shows no numbers, and nothing may count, score or reward them.
({double meal, double sugar, double fat}) fuelAt(double h) {
  if (h < 0) h = 0;
  final meal = .92 / (1 + math.exp((h - 3.2) / .9));
  final rest = 1 - meal;
  final fat = rest * (.30 + .55 * (1 - math.exp(-h / 26)));
  return (meal: meal, sugar: rest - fat, fat: fat);
}

/// The hours to label under the fuel picture: the start, the goal, and a few even steps between that keep clear of the
/// goal's own label. [spanH] is how many hours the picture covers (the goal, or the hours fasted once past it).
List<double> fuelTicks(double goalH, double spanH) {
  const steps = [1.0, 2.0, 3.0, 4.0, 6.0, 8.0, 12.0, 24.0];
  final step = steps.firstWhere((s) => spanH / s <= 4.2, orElse: () => 24);
  final out = <double>[];
  for (var h = 0.0; h < spanH - step * .6; h += step) {
    if (h > 0 && (h - goalH).abs() < step * .6) continue;
    out.add(h);
  }
  if (!out.contains(goalH) && goalH <= spanH) out.add(goalH);
  out.sort();
  return out;
}

/// The stages to mark on Today's curve: every stage after the first that begins before the goal, by how far along the
/// curve it begins (0..1). state: 0 still ahead, 1 reached, 2 the stage the body is in now. Never a stage beyond the goal.
List<({String id, double t, int state})> stageMarks(double elapsedH, double goalH) {
  final now = bodyStage(math.max(elapsedH, 0));
  return [
    for (var i = 1; i < body.length; i++)
      if (body[i].from < goalH) (id: body[i].id, t: body[i].from / goalH, state: i == now ? 2 : (i < now ? 1 : 0)),
  ];
}
