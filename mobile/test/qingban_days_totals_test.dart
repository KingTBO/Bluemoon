// Where the two large numbers at the top of 轻伴's Days stand (0.333.1; Tengbo, 2026-12-28, of 断食次数 on his phone:
// "我们是不是可以把这个断时次数稍微往右移一点？是不是贴太近了？"): the count over the right one of the two tiles under it, as
// the total stands over the left one, and always the two in one size.
//
// And the ring of the chosen day in the calendar, which keeps clear of the 农历 days round it.
//
// They are measured in the app's own letters: the tests' font draws every digit as wide as it is tall.
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'me_test.dart' show k, r;
import 'qingban_days_test.dart' show at0, openDays;

/// [n] fasts of 16 hours, one a day, the last one yesterday.
List<Map<String, dynamic>> daily(int n) => [
      for (var i = 1; i <= n; i++)
        {
          'id': 'a$i',
          'start': at0.subtract(Duration(days: i)).millisecondsSinceEpoch - 16 * H,
          'end': at0.subtract(Duration(days: i)).millisecondsSinceEpoch,
          'goalH': 16,
          'plan': '16',
        },
    ];

void main() {
  setUpAll(() async {
    final f = FontLoader(kFont)..addFont(rootBundle.load('assets/fonts/InstrumentSans-Bold.ttf'));
    await f.load();
  });
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
  });

  for (final size in const [Size(360, 740), Size(375, 667), Size(393, 852), Size(412, 915), Size(430, 932)]) {
    testWidgets('${size.width.round()} wide: the count stands over the right tile as the total does over the left', (t) async {
      await openDays(t, fasts: daily(28), size: size);
      expect(find.descendant(of: k('stFasts'), matching: find.text('28')), findsOneWidget);
      expect(r(t, 'stHours').left - r(t, 'tile-burn').left, closeTo(4, .01));
      expect(r(t, 'stFasts').left - r(t, 'tile-avg').left, closeTo(4, .01));
      expect(t.takeException(), isNull);
    });
  }

  for (final size in const [Size(320, 568), Size(360, 740), Size(393, 852)]) {
    testWidgets('${size.width.round()} wide, 5,120 hours in 320 fasts: the count moves on, one size, on the page', (t) async {
      await openDays(t, fasts: daily(320), size: size);
      final unit = t.getRect(find.descendant(of: k('stHours'), matching: find.text('小时')));
      final n = t.getRect(find.descendant(of: k('stFasts'), matching: find.text('320')));
      expect(n.left - unit.right, greaterThan(15));
      expect(r(t, 'stFasts').right, lessThanOrEqualTo(size.width - 16));
      expect(t.getRect(k('totN')).height, closeTo(n.height, 1.5), reason: 'the two numbers are one size');
      expect(t.takeException(), isNull);
    });
  }

  // the ring of the chosen day reaches the edge of its box ([DayDot]): it touched the 农历 day under it (Tengbo, the same
  // evening: "外面的这个圆圈 … 好像遮住下面的那个字了")
  for (final (size, at, what) in [
    (const Size(320, 640), at0, 'a dot'),
    (const Size(360, 740), at0, 'a dot'),
    (const Size(393, 852), at0, 'a dot'),
    (const Size(430, 932), at0, 'a dot'),
    (const Size(393, 852), DateTime(2027, 2, 20, 13, 10), 'a lantern'),
  ]) {
    testWidgets('${size.width.round()} wide, $what: the ring of the chosen day keeps clear of the 农历 days over and under it', (t) async {
      await openDays(t, at: at, size: size);
      String key(int d) => dayKey(DateTime(at.year, at.month, d, 12).millisecondsSinceEpoch);
      Rect lunar(int d) => t.getRect(find.descendant(of: k('day-${key(d)}'), matching: k('lunar')));
      final box = r(t, 'dot-${key(1)}').height, day = r(t, 'day-${key(16)}');
      expect(lunar(16).top - (day.top + box), greaterThanOrEqualTo(3));
      expect(day.top - lunar(9).bottom, greaterThanOrEqualTo(2));
      expect(lunar(16).bottom, lessThanOrEqualTo(day.bottom));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('large text: both stay on the page, one size', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await openDays(t, fasts: daily(80), size: const Size(360, 740));
    final n = t.getRect(find.descendant(of: k('stFasts'), matching: find.text('80')));
    expect(t.getRect(k('totN')).height, closeTo(n.height, 1.5));
    expect(r(t, 'stHours').right, lessThan(n.left));
    expect(r(t, 'stFasts').right, lessThanOrEqualTo(344));
    expect(t.takeException(), isNull);
  });
}
