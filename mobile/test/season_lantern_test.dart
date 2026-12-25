// 轻伴's 节后轻断季, 元宵 night in the moon's close-up (Tengbo picked 孔明灯 for it, 2026-12-10): a full moon whatever
// the fast, sky lanterns rising past it, 「元宵快乐，月亮圆满。」 above the time. Its own file: it loads the Moon's real
// surface (OrbAssets), which waits on other tests' leftover timers when it runs after them in one file.
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/screens/today.dart' show TodayScreen;
import 'package:fasting_app/state/season.dart';
import 'package:fasting_app/ui/sky_lanterns.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'me_test.dart' show step, k;
import 'support/clock.dart';
import 'today_pull_test.dart' as pull;

void main() {
  final clock = TodayScreen.clock;
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    TodayScreen.clock = clock;
  });

  // before noon 元宵 night is the night before (the preview's day 8), after noon the coming one (day 7): both, on purpose
  for (final at in [DateTime(2026, 12, 15, 9, 30), DateTime(2026, 12, 15, 20, 30)]) {
    testWidgets('the close-up: a full moon, 孔明灯 rising and 元宵快乐; on another night the fast\'s own moon (${at.hour}:30)', (t) async {
      editionOverride = Edition.china; // no China server in this test, so no sign-in gate
      pinNow(at, t);
      final s = await pull.today(t);
      final now = Now.ms();
      s.setSpringPreview(Now.dt().hour < 12 ? 8 : 7, now); // 元宵 is the preview's day 7; before noon it is that night still
      await step(t, 600);
      await t.tap(k('orb'));
      await step(t, 1500);
      expect(k('moonCloseUp'), findsOneWidget);
      expect(k('moonLanterns'), findsOneWidget);
      expect(find.byType(SkyLanterns), findsOneWidget);
      expect(find.text('元宵快乐，月亮圆满。'), findsOneWidget);
      // the pill names the night; Today's season card under the close-up says 「今晚元宵 · …」 too (0.227.0), so the pill is
      // found apart from that note (the test previews 元宵 night after noon by the real clock, when both show)
      expect(
        find.byWidgetPredicate((w) => w is Text && w.key != const ValueKey('springCardNote') && (w.data ?? '').startsWith('元宵 · ')),
        findsOneWidget,
        reason: 'the pill names the night',
      );
      await t.tap(k('moonClose'));
      await step(t, 1200);
      s.setSpringPreview(3, now);
      await step(t, 600);
      await t.tap(k('orb'));
      await step(t, 1500);
      expect(k('moonCloseUp'), findsOneWidget);
      expect(k('moonLanterns'), findsNothing);
      expect(find.text('元宵快乐，月亮圆满。'), findsNothing);
      await t.tap(k('moonClose'));
      await step(t, 1200);
    });
  }
}
