// 轻伴's takeout pass (0.280.0; Tengbo, 2026-12-21: ending the fast to open a takeout app was "too harsh", a pass on
// every fast "will completely break the purpose", so "max 15 mins in total ... within that week ... day 1 you use 3 mins
// then you still have 12 mins left"): the rules alone, on fixed days. The screens are in takeout_shield_test.dart.
import 'package:fasting_app/core/takeout_pass.dart';
import 'package:flutter_test/flutter_test.dart';

const m = 60000;
int at(int y, int mo, int d, [int h = 12, int mi = 0, int s = 0]) => DateTime(y, mo, d, h, mi, s).millisecondsSinceEpoch;

void main() {
  // Wednesday 23 December 2026; its week began on Monday the 21st
  final wed = at(2026, 12, 23);

  test('15 minutes a week, and the question offers 10 or all that is left', () {
    const none = TakeoutPass();
    expect(passLeft(none, wed), 15);
    expect(passChoices(15), [10, 15]);
    expect(passChoices(11), [10, 11]);
    expect(passChoices(10), [10], reason: 'one choice when 10 is all that is left');
    expect(passChoices(4), [4]);
    expect(passChoices(0), isEmpty);
    expect(passWeekKey(wed), '2026-12-21');
  });

  test('opening takes the minutes at once and runs by the clock', () {
    final p = passGrant(const TakeoutPass(), wed, 10);
    expect(p, TakeoutPass(week: '2026-12-21', used: 10, from: wed, until: wed + 10 * m));
    expect(passOpen(p, wed), isTrue);
    expect(passLeft(p, wed), 5);
    expect(passOpenMin(p, wed), 10);
    expect(passOpenMin(p, wed + 3 * m + 1000), 7, reason: 'rounded up: 6 minutes 59 seconds reads 7');
    expect(passOpen(p, wed + 10 * m), isFalse);
    expect(passOpenMin(p, wed + 10 * m), 0);
  });

  test('never two at once, never more than is left, never nothing', () {
    final p = passGrant(const TakeoutPass(), wed, 10);
    expect(passGrant(p, wed + m, 5), p, reason: 'a pass is open');
    final over = passSettle(p, wed + 11 * m);
    expect(over, const TakeoutPass(week: '2026-12-21', used: 10));
    expect(passGrant(over, wed + 11 * m, 6), over, reason: 'only 5 are left');
    expect(passGrant(over, wed + 11 * m, 0), over);
    final last = passGrant(over, wed + 11 * m, 5);
    expect(passLeft(last, wed + 11 * m), 0);
    final done = passSettle(last, wed + 20 * m);
    expect(passGrant(done, wed + 20 * m, 1), done, reason: 'the week is used up');
    expect(passChoices(passLeft(done, wed + 20 * m)), isEmpty);
  });

  test('"day 1 you use 3 mins then you still have 12 mins left": the shield back early gives whole minutes back', () {
    final p = passGrant(const TakeoutPass(), wed, 10);
    final back = passEnd(p, wed + 3 * m);
    expect(back, const TakeoutPass(week: '2026-12-21', used: 3));
    expect(passLeft(back, wed + 3 * m), 12);
    // a started minute is a used minute
    expect(passLeft(passEnd(p, wed + 3 * m + 1000), wed + 4 * m), 11);
    expect(passLeft(passEnd(p, wed + 9 * m + 30000), wed + 10 * m), 5, reason: 'half a minute left gives nothing back');
    expect(passEnd(back, wed + 5 * m), back, reason: 'nothing is open');
  });

  test('the fast ends while the apps are open: the minutes not used go back, from the moment it ended', () {
    final p = passGrant(const TakeoutPass(), wed, 15);
    // ended on the widget 4 minutes in; the app hears of it 2 hours later
    final s = passSettle(p, wed + 120 * m, fastEnd: wed + 4 * m);
    expect(s, const TakeoutPass(week: '2026-12-21', used: 4));
    // the fast ended after the pass was over anyway
    expect(passSettle(p, wed + 120 * m, fastEnd: wed + 60 * m), const TakeoutPass(week: '2026-12-21', used: 15));
    // an older fast's end (the one that ran was not kept) never gives back more than this pass took
    final two = passGrant(const TakeoutPass(week: '2026-12-21', used: 5), wed, 10);
    expect(passSettle(two, wed + m, fastEnd: wed - 600 * m), const TakeoutPass(week: '2026-12-21', used: 5));
    // while the fast runs nothing changes before the pass's minute
    expect(passSettle(p, wed + 14 * m), p);
  });

  test('Monday at midnight the week starts again, and nothing carries over', () {
    final used = passSettle(passGrant(const TakeoutPass(), wed, 10), wed + 11 * m);
    final sun = at(2026, 12, 27, 23, 59, 59), mon = at(2026, 12, 28, 0, 0, 0);
    expect(passLeft(used, sun), 5);
    expect(passLeft(used, mon), 15, reason: 'not 20: the 5 not used are gone');
    expect(passSettle(used, mon), const TakeoutPass());
    expect(passWeekKey(sun), '2026-12-21');
    expect(passWeekKey(mon), '2026-12-28');
    // New Year falls inside a week: Friday 1 January 2027 still belongs to Monday 28 December
    expect(passWeekKey(at(2027, 1, 1)), '2026-12-28');
  });

  test('a pass opened on Sunday night runs on into Monday and is counted in the week it was taken', () {
    final sun = at(2026, 12, 27, 23, 55);
    final p = passGrant(const TakeoutPass(week: '2026-12-21', used: 5), sun, 10);
    final mon = at(2026, 12, 28, 0, 2);
    expect(passOpen(p, mon), isTrue, reason: 'midnight does not cut it off');
    expect(passSettle(p, mon), p);
    expect(passLeft(p, mon), 15, reason: 'the new week is whole');
    // she puts the shield back at 00:02: the minutes go back to last week, which is over, and this week has 15
    final shut = passSettle(passEnd(p, mon), mon);
    expect(shut, const TakeoutPass());
    expect(passLeft(shut, mon), 15);
    // or it runs out at 00:05
    expect(passSettle(p, at(2026, 12, 28, 0, 6)), const TakeoutPass());
  });

  test('what is kept on the phone reads back the same, and rubbish reads as nothing', () {
    final p = passGrant(const TakeoutPass(), wed, 10);
    expect(TakeoutPass.from(p.toJson()), p);
    expect(TakeoutPass.from(null), const TakeoutPass());
    expect(TakeoutPass.from({'week': 3, 'used': 'x'.length, 'until': 2.0}), const TakeoutPass(used: 1, until: 2));
    // more used than a week holds never reads as less than nothing left
    expect(passLeft(const TakeoutPass(week: '2026-12-21', used: 40), wed), 0);
  });
}
