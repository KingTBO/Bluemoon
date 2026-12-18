// The everyday ladder for first-timers (Tengbo, 2026-12-10): 13:11 or 16:8 to begin, "先尝试4-5次的16+8 再开始18+6
// 然后再20+4". 18:6 and 20:4 stay open as Advanced and lose the tag after 4 fasts at the rung below.
import 'package:flutter_test/flutter_test.dart';
import 'package:fasting_app/core/core.dart';


Fast done(int i, int h) {
  final s = DateTime(2026, 11, 1).millisecondsSinceEpoch + i * 24 * H;
  return Fast(start: s, end: s + h * H, goalH: h.toDouble());
}

void main() {
  final first = Profile(fastedBefore: false, safety: false);
  test('a first-timer: 13:11 and 16:8 open, 18:6 and 20:4 Advanced', () {
    expect(planStatus('13', first, const []).st, 'ok');
    expect(planStatus('16', first, const []).st, 'ok');
    expect(planStatus('18', first, const []).st, 'soft');
    expect(planStatus('20', first, const []).st, 'soft');
    expect(planStatus('23', first, const []).st, 'locked');
  });
  test('18:6 loses Advanced after 4 fasts of 16 h, not 3', () {
    final three = [for (var i = 0; i < 3; i++) done(i, 16)];
    expect(planStatus('18', first, three).st, 'soft');
    expect(planStatus('18', first, [...three, done(3, 16)]).st, 'ok');
    expect(planStatus('20', first, [...three, done(3, 16)]).st, 'soft');
  });
  test('20:4 after 4 fasts of 18 h; 23:1 keeps its 3 fasts of 20 h', () {
    final f = [for (var i = 0; i < 4; i++) done(i, 18)];
    expect(planStatus('20', first, f).st, 'ok');
    final g = [for (var i = 0; i < 3; i++) done(i, 20)];
    expect(planStatus('23', first, g).st, 'ok');
    expect(planStatus('23', first, g).need, 3);
  });
  test('people who have fasted before: everything open', () {
    final before = Profile(fastedBefore: true, safety: false);
    for (final id in ['13', '16', '18', '20', '23']) {
      expect(planStatus(id, before, const []).st, 'ok');
    }
  });
  test('the note: the whole ladder, or only the last step', () {
    expect(planStepNote(false), 'New to fasting? Do 16:8 four or five times first, then try 18:6, then 20:4.');
    expect(planStepNote(true), '刚开始断食，建议先做 4 到 5 次 16:8，再试 18:6，然后再到 20:4。');
    expect(planStepNote(false, past16: true), 'Do 18:6 four or five times first, then 20:4.');
  });
}
