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
      // the greeting names the night; the pill is the place and the sky's next turn, as on every night (0.334.0; it said
      // 「元宵 · 已断食 …」 before, when the pill still told the fast)
      expect(t.widget<Text>(k('stillTurn')).data, matches(RegExp(r'^日[出落] \d\d:\d\d$')));
      expect(find.textContaining('已断食').hitTestable(), findsNothing, reason: 'the fast is in the window behind the small moon\'s pill');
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
