import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';

import '../core/core.dart';
import '../native/haptics.dart';
import '../native/location.dart';
import '../state/store.dart';
import '../ui/fmt.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import '../ui/toast.dart';
import 'me.dart';

// The sheets that open from Me, built like the web app's (js/app.js): choiceSheet, placeSheet and placeFind, timeOffSheet,
// offTravelSheet and offUnwellSheet, careSheet and careConfirm, bodySheet and startSheet, and Erase everything.

int _now() => DateTime.now().millisecondsSinceEpoch;
const _spr = Cubic(.2, 1, .3, 1); // the web app's --spr

String themeLabel(String t, bool zh) => switch (t) {
  'light' => zh ? '浅色' : 'Light',
  'dark' => zh ? '深色' : 'Dark',
  _ => zh ? '自动' : 'Auto',
};

/// Swap the open sheet for another (the web app replaces the sheet's content).
void _swap(BuildContext c, void Function() open) {
  Navigator.of(c).pop();
  open();
}

// ---------- Language and Appearance: a list with a check mark, like iOS Settings ----------
void choiceSheet(BuildContext context, Store s, String k) => showSheet(context, (c) => _Choice(s: s, k: k));

class _Choice extends StatelessWidget {
  final Store s;
  final String k;
  const _Choice({required this.s, required this.k});
  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context);
    String l(String en, String z) => zh ? z : en;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final opts = k == 'lang'
            ? [('en', 'English', ''), ('zh', '中文', '')]
            : [('auto', l('Auto', '自动'), l('Follows your phone', '跟随手机')), ('light', l('Light', '浅色'), ''), ('dark', l('Dark', '深色'), '')];
        final cur = k == 'lang' ? (zh ? 'zh' : 'en') : s.theme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHead(k == 'lang' ? l('Language', '语言') : l('Appearance', '外观')),
            Group(
              children: [
                for (final o in opts)
                  PickRow(
                    key: ValueKey('pick-${o.$1}'),
                    title: o.$2,
                    sub: o.$3,
                    sel: cur == o.$1,
                    onTap: () {
                      Haptics.play('select');
                      if (k == 'lang') {
                        s.setLang(o.$1);
                        // the language closes the sheet after a beat; Appearance stays open so the change shows behind it
                        Future.delayed(const Duration(milliseconds: 180), () {
                          if (context.mounted) Navigator.of(context).maybePop();
                        });
                      } else {
                        s.set(() => s.theme = o.$1);
                      }
                    },
                  ),
              ],
            ),
            Btn(l('Done', '完成'), sec: true, onTap: () => Navigator.of(context).pop()),
          ],
        );
      },
    );
  }
}

/// A choice row (the web app's .plan): a bold title, an optional grey line, and a check mark when chosen.
class PickRow extends StatelessWidget {
  final String title, sub;
  final bool sel;
  final VoidCallback onTap;
  final Widget? end;
  const PickRow({super.key, required this.title, this.sub = '', required this.sel, required this.onTap, this.end});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    return Pressable(
      scale: 1,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.3, color: pal.label),
                    ),
                    if (sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2)),
                  ],
                ),
              ),
              end ??
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 220),
                    opacity: sel ? 1 : 0,
                    child: LineIcon(LineIcon.check, size: 22, stroke: 2.4, color: pal.link),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------- Sunrise and sunset ----------
void placeSheet(BuildContext context, Store s) => showSheet(context, (c) => _PlaceSheet(s: s));

class _PlaceSheet extends StatefulWidget {
  final Store s;
  const _PlaceSheet({required this.s});
  @override
  State<_PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends State<_PlaceSheet> {
  bool _busy = false;

  void _geo() {
    final zh = Lang.of(context), s = widget.s;
    if (_busy) return;
    setState(() => _busy = true);
    Toast.show(context, zh ? '正在定位…' : 'Finding your location…');
    Locate.once().then((fix) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (fix.ok) {
        s.setPlace(Place('here', lat: fix.lat, lon: fix.lon, zone: deviceZone()));
        Haptics.play('select');
        Toast.show(context, zh ? '已使用你的位置。' : 'Using your location.');
      } else {
        final n = placeName(s.place, zh);
        Toast.show(
          context,
          fix.why == 'denied' ? (zh ? '没有获得位置权限，先使用$n。' : 'Location wasn’t allowed, so Lightly is using $n.') : (zh ? '没能获取你的位置，先使用$n。' : 'Couldn’t get your location, so Lightly is using $n.'),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), s = widget.s;
    String l(String en, String z) => zh ? z : en;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final now = _now(), p = s.place, stale = hereStale(p), auto = p.key == 'zone' || stale, here = p.key == 'here' && !stale;
        final t = sunTimes(placeInfo(p, now), now), pol = t.polar != null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHead(l('Sunrise and sunset', '日出日落')),
            Group(
              children: [
                ValueRow(l('Sunrise', '日出'), value: pol ? '–' : clockH(t.rise)),
                ValueRow(l('Sunset', '日落'), value: pol ? '–' : clockH(t.set)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 8, 32, 6),
              child: Text(
                l('Matched to', '依据'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: pal.label2),
              ),
            ),
            Group(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              children: [
                PickRow(
                  key: const ValueKey('placeAuto'),
                  title: zoneName(deviceZone(), zh),
                  sub: l('Your phone’s time zone. Automatic.', '手机的时区，自动跟随。'),
                  sel: auto,
                  onTap: () {
                    Haptics.play('select');
                    s.setPlace(Place.zoneOnly);
                  },
                ),
                PickRow(
                  key: const ValueKey('placeGeo'),
                  title: l('Precise location', '精确位置'),
                  sub: stale ? l('Saved before your trip. Tap to update.', '是旅行前的位置，点一下更新。') : l('A few minutes more exact.', '再准确几分钟。'),
                  sel: here,
                  end: _busy ? const CupertinoActivityIndicator() : null,
                  onTap: _geo,
                ),
                if (!auto && !here) PickRow(title: placeName(p, zh), sub: l('Chosen by you', '你选的城市'), sel: true, onTap: () => Navigator.of(context).pop()),
                PickRow(
                  key: const ValueKey('placeFind'),
                  title: l('Another city', '其他城市'),
                  sel: false,
                  end: const Chev(),
                  onTap: () => _swap(context, () => showSheet(context, (c) => _CityFind(s: s))),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 0, 32, 16),
              child: Text(l('Your location never leaves this phone.', '你的位置不会离开这台手机。'), style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2)),
            ),
          ],
        );
      },
    );
  }
}

class _CityFind extends StatefulWidget {
  final Store s;
  const _CityFind({required this.s});
  @override
  State<_CityFind> createState() => _CityFindState();
}

class _CityFindState extends State<_CityFind> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), s = widget.s;
    String l(String en, String z) => zh ? z : en;
    final hits = searchCities(q, zh);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('Another city', '其他城市')),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: CupertinoSearchTextField(key: const ValueKey('cityQ'), autofocus: true, placeholder: l('City or country', '城市或国家'), onChanged: (v) => setState(() => q = v)),
        ),
        if (q.trim().isEmpty)
          Note(l('For example Oslo, Chengdu or Mecca.', '例如 奥斯陆、成都 或 麦加。'), size: 13)
        else if (hits.isEmpty)
          Note(l('No city by that name. Try a bigger city nearby.', '没有找到这个城市，试试附近的大城市。'), size: 13)
        else
          Group(
            children: [
              for (final h in hits)
                PickRow(
                  key: ValueKey('city-${h.id}'),
                  title: h.name,
                  sub: h.sub,
                  sel: false,
                  onTap: () {
                    Haptics.play('select');
                    s.setPlace(h.place);
                    _swap(context, () => placeSheet(context, s));
                  },
                ),
            ],
          ),
        Btn(l('Back', '返回'), sec: true, onTap: () => _swap(context, () => placeSheet(context, s))),
      ],
    );
  }
}

// ---------- Time off ----------
void timeOffSheet(BuildContext context, Store s) => showSheet(context, (c) => _TimeOff(s: s));

class _TimeOff extends StatefulWidget {
  final Store s;
  const _TimeOff({required this.s});
  @override
  State<_TimeOff> createState() => _TimeOffState();
}

class _TimeOffState extends State<_TimeOff> {
  String page = 'menu'; // menu, travel, unwell
  int days = 3;

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), s = widget.s, now = _now(), o = s.offNow(now);
    String l(String en, String z) => zh ? z : en;
    String lc(String en, String z, String enc, String zc) => s.care ? l(enc, zc) : l(en, z);
    // the page changes slide in from the side like the web app's sheet swap, sized to the new content
    final Widget body;
    if (o != null) {
      body = _active(context, o, l, lc);
    } else if (page == 'travel') {
      body = _travel(context, l, lc);
    } else if (page == 'unwell') {
      body = _unwell(context, l, lc);
    } else {
      body = _menu(context, l, lc);
    }
    return AnimatedSize(
      duration: const Duration(milliseconds: 350),
      curve: _spr,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        transitionBuilder: (c, a) => FadeTransition(opacity: a, child: c),
        child: KeyedSubtree(key: ValueKey(o != null ? 'on' : page), child: body),
      ),
    );
  }

  Widget _active(BuildContext context, TimeOff o, String Function(String, String) l, String Function(String, String, String, String) lc) {
    final pal = Palette.of(context), zh = Lang.of(context), now = _now(), n = offDayNo(o, now).clamp(1, o.days);
    final back = keyToMs(addDays(dayKey(o.start), o.days));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(
          o.kind == 'travel' ? l('Travelling', '旅行中') : l('Taking a rest', '好好休息'),
          lede: o.kind == 'travel'
              ? lc('Your streak is waiting. Nothing to do until you are back.', '连续记录在等你。回来之前什么都不用做。', 'Nothing to do until you are back.', '回来之前什么都不用做。')
              : lc('Rest well. Your streak is on hold and long fasts stay paused.', '好好休息。连续记录暂停，长时间断食也保持暂停。', 'Rest well. Fasting is on hold.', '好好休息，断食先暂停。'),
        ),
        Group(
          children: [
            Padding(
              key: const ValueKey('offCard'),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l('Day $n of ${o.days}', '第 $n 天，共 ${o.days} 天'),
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: pal.label),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      for (var i = 1; i <= o.days; i++)
                        Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i < n ? pal.label2 : (i == n ? pal.tint : null),
                            border: Border.all(color: i == n ? pal.tint : pal.label2, width: 1.5),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(l('Back to fasting on ', '恢复断食：') + dateLbl(back, zh), style: TextStyle(fontSize: 14, color: pal.label2)),
                ],
              ),
            ),
          ],
        ),
        Btn(
          l('I’m back, end the break', '我回来了，结束休息'),
          onTap: () {
            widget.s.endOff(_now());
            Haptics.play('select');
            Navigator.of(context).pop();
            Toast.show(context, lc('Welcome back. Your streak is where you left it.', '欢迎回来。连续记录还在原来的位置。', 'Welcome back.', '欢迎回来。'));
          },
        ),
        Btn(l('Keep resting', '继续休息'), sec: true, onTap: () => Navigator.of(context).pop()),
      ],
    );
  }

  Widget _menu(BuildContext context, String Function(String, String) l, String Function(String, String, String, String) lc) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(
          l('Time off', '休息一下'),
          lede: lc('Life comes first. Choose a break and your streak waits for you.', '生活优先。选择休息，连续记录会等着你。', 'Life comes first. Choose a break and Lightly waits for you.', '生活优先。选择休息，轻伴会等着你。'),
        ),
        _OffOpt(
          key: const ValueKey('offTravel'),
          kind: 'travel',
          title: l('Travel', '旅行'),
          sub: l('Away from your routine. You choose how many days, up to 14.', '暂时离开日常节奏。选择天数，最多 14 天。'),
          onTap: () => setState(() => page = 'travel'),
        ),
        _OffOpt(
          key: const ValueKey('offUnwell'),
          kind: 'unwell',
          title: l('I feel unwell', '我感觉不舒服'),
          sub: l('A two-week break starts right away. End it whenever you are ready.', '立即开始两周休息，准备好了随时结束。'),
          onTap: () => setState(() => page = 'unwell'),
        ),
      ],
    );
  }

  void _go(String kind, int d) {
    final zh = Lang.of(context), s = widget.s;
    String lc(String en, String z, String enc, String zc) => s.care ? (zh ? zc : enc) : (zh ? z : en);
    s.startOff(kind, d, _now());
    Haptics.play('medium');
    Navigator.of(context).pop();
    Toast.show(
      context,
      kind == 'travel'
          ? lc('Safe travels. Your streak will wait.', '旅途平安，连续记录会等你。', 'Safe travels.', '旅途平安。')
          : lc('Take care. Your streak is on hold for two weeks.', '多保重。连续记录暂停两周。', 'Take care. Rest for two weeks.', '多保重，好好休息两周。'),
    );
  }

  Widget _travel(BuildContext context, String Function(String, String) l, String Function(String, String, String, String) lc) {
    final pal = Palette.of(context), zh = Lang.of(context), end = keyToMs(addDays(dayKey(_now()), days));
    const picks = [3, 7, 10, 14];
    void set(int d) {
      if (d == days) return;
      Haptics.play('select');
      setState(() => days = d.clamp(1, offMax));
    }

    Widget step(String k, String d, bool on, int by, String label) => Semantics(
      button: true,
      label: label,
      enabled: on,
      child: Pressable(
        key: ValueKey(k),
        scale: .92,
        onTap: on ? () => set(days + by) : () {},
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: on ? 1 : .3,
          child: Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
            child: LineIcon(d, size: 22, stroke: 2, color: pal.label),
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(
          l('Travel', '旅行'),
          lede: lc(
            'How long will you be away? Your streak keeps, and you can end the break early.',
            '你要离开多久？连续记录会保留，也可以提前结束。',
            'How long will you be away? You can end the break early.',
            '你要离开多久？也可以提前结束。',
          ),
        ),
        Group(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      step('offMinus', 'M6 12h12', days > 1, -1, l('One day less', '少一天')),
                      SizedBox(
                        width: 96,
                        child: Column(
                          children: [
                            Text(
                              '$days',
                              key: const ValueKey('offN'),
                              style: TextStyle(fontSize: 56, height: 1, fontWeight: FontWeight.w700, letterSpacing: -1.1, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l(days == 1 ? 'day' : 'days', '天'),
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: pal.label2),
                            ),
                          ],
                        ),
                      ),
                      step('offPlus', 'M6 12h12M12 6v12', days < offMax, 1, l('One day more', '多一天')),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: Seg(labels: [for (final n in picks) '$n'], selected: picks.contains(days) ? picks.indexOf(days) : null, onTap: (i) => set(picks[i])),
                ),
              ],
            ),
            ValueRow(l('Back to fasting', '恢复断食'), value: dateLbl(end, zh)),
          ],
        ),
        Btn(l('Start travel break', '开始旅行休息'), onTap: () => _go('travel', days)),
        Btn(l('Back', '返回'), sec: true, onTap: () => setState(() => page = 'menu')),
      ],
    );
  }

  Widget _unwell(BuildContext context, String Function(String, String) l, String Function(String, String, String, String) lc) {
    final zh = Lang.of(context), end = keyToMs(addDays(dayKey(_now()), 14));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(
          l('I feel unwell', '我感觉不舒服'),
          lede: l(
            'Thank you for listening to your body. If you are fasting now, it is fine to stop and eat. If this feels serious, please see a doctor.',
            '谢谢你倾听身体的声音。如果你正在断食，停下来吃点东西没有问题。如果情况严重，请就医。',
          ),
        ),
        Group(
          children: [
            ValueRow(l('Break length', '休息时长'), value: l('2 weeks', '两周')),
            ValueRow(l('Back to fasting', '恢复断食'), value: dateLbl(end, zh)),
          ],
        ),
        Note(
          lc(
            'Your streak is kept. Long fasts stay paused. You can end the break early from Me, Time off.',
            '连续记录会保留，长时间断食保持暂停。你可以在“我的 · 休息一下”里提前结束。',
            'You can end the break early from Me, Time off.',
            '你可以在“我的 · 休息一下”里提前结束。',
          ),
        ),
        Btn(l('Start 2-week break', '开始两周休息'), onTap: () => _go('unwell', 14)),
        Btn(l('Back', '返回'), sec: true, onTap: () => setState(() => page = 'menu')),
      ],
    );
  }
}

/// A big choice card of Time off (the web app's .offopt): a tinted square with a filled plane or heart, a title and a line.
class _OffOpt extends StatelessWidget {
  final String kind, title, sub;
  final VoidCallback onTap;
  const _OffOpt({super.key, required this.kind, required this.title, required this.sub, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Pressable(
        scale: .98,
        onTap: () {
          Haptics.play('light');
          onTap();
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 84),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(16)),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: pal.tint.withValues(alpha: .3), borderRadius: BorderRadius.circular(14)),
                child: kind == 'travel'
                    ? Transform.rotate(angle: .785398, child: LineIcon(_plane, size: 26, fill: true, color: pal.label))
                    : LineIcon(_heartFill, size: 30, fill: true, color: pal.label),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: pal.label),
                    ),
                    const SizedBox(height: 2),
                    Text(sub, style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2)),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              const Chev(),
            ],
          ),
        ),
      ),
    );
  }

  static const _plane = 'M22 15.5v-2l-8-5V3a1.5 1.5 0 0 0-3 0v5.5l-8 5v2l8-2.5v5.5l-2 1.5v1.5l3.5-1 3.5 1v-1.5l-2-1.5V13z';
  static const _heartFill = 'M12 20.3s-7.6-4.6-7.6-10.3A4.3 4.3 0 0 1 12 7.4 4.3 4.3 0 0 1 19.6 10c0 5.7-7.6 10.3-7.6 10.3Z';
}

// ---------- Health answers (Care mode) ----------
const _careTxt = {
  'preg': ['Pregnant or breastfeeding', '怀孕或哺乳期'],
  'diab': ['I take medication for diabetes', '我在服用糖尿病药物'],
  'ed': ['I have had an eating disorder', '我有过进食障碍'],
  'earlier': ['Answered earlier', '之前的回答'],
};

void careSheet(BuildContext context, Store s) => showSheet(context, (c) => _Care(s: s));

class _Care extends StatefulWidget {
  final Store s;
  const _Care({required this.s});
  @override
  State<_Care> createState() => _CareState();
}

class _CareState extends State<_Care> {
  String page = 'list'; // list, confirm, now, never, wait
  String k = '';
  bool pro = false; // "A health professional ... said it is fine"

  void _to(String p, [String key = '']) => setState(() {
    page = p;
    k = key;
    pro = false;
  });

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context);
    String l(String en, String z) => zh ? z : en;
    return ListenableBuilder(
      listenable: widget.s,
      builder: (context, _) => AnimatedSize(
        duration: const Duration(milliseconds: 350),
        curve: _spr,
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 240),
          transitionBuilder: (c, a) => FadeTransition(opacity: a, child: c),
          child: KeyedSubtree(key: ValueKey('$page$k'), child: _page(context, l)),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, String Function(String, String) l) {
    final s = widget.s, now = _now(), zh = Lang.of(context);
    switch (page) {
      case 'confirm':
        final was = s.care;
        var what = was ? l('Care mode is already on.', '关怀模式已经开启。') : l('Fasts stay at 16:8 or shorter, with no streaks.', '断食最长 16:8，没有连续天数。');
        if (k == 'ed') what += l(' Friends is hidden.', '朋友标签页会隐藏。');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const WarnIcon(care: true),
            _ctrHead(context, was ? l('Add this answer?', '加入这个回答？') : l('Turn on Care mode?', '开启关怀模式？'), what + l(' You can undo it for 24 hours.', '24 小时内可以撤销。')),
            Btn(l('Cancel', '取消'), sec: true, onTap: () => _to('list')),
            LockedHold(
              key: const ValueKey('careGo'),
              label: was ? l('Add this answer', '加入这个回答') : l('Turn on Care mode', '开启关怀模式'),
              ready: was ? l('Hold to add', '按住加入') : l('Hold to turn on', '按住开启'),
              color: const Color(0xFFB35C00),
              onDone: () {
                s.careAdd(k, _now());
                _to('list');
              },
            ),
          ],
        );
      case 'now':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHead(
              l('No longer pregnant or breastfeeding?', '不再怀孕或哺乳了吗？'),
              lede: l('Care mode eases once nothing else is ticked. Please check with your doctor before longer fasts.', '没有其他勾选时，关怀模式会放宽。想断食更久之前，请先咨询医生。'),
            ),
            Btn(
              l('Yes, update', '是的，更新'),
              onTap: () {
                s.careDrop([k], _now());
                Haptics.play('select');
                _to('list');
              },
            ),
            Btn(l('Not now', '先不用'), sec: true, onTap: () => _to('list')),
          ],
        );
      case 'never':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHead(
              l('We’ll keep this on for you', '我们会一直为你保持'),
              lede: l('If a health professional supports a change, please contact us. Our details are on the Privacy page.', '如果有医护人员支持你调整，请联系我们。联系方式在隐私政策页。'),
            ),
            Btn(l('Privacy Policy', '隐私政策'), onTap: () => openPage('privacy', zh)),
            Btn(l('Back', '返回'), sec: true, onTap: () => _to('list')),
          ],
        );
      case 'wait':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHead(
              l('My situation has changed', '我的情况变了'),
              lede: l('Only a doctor, midwife or dietitian who knows you can say whether longer fasts are right for you.', '只有了解你情况的医生、助产士或营养师，才能判断更长的断食是否适合你。'),
            ),
            Group(
              children: [
                CheckRow(key: const ValueKey('carePro'), label: l('A health professional who knows my situation said it is fine', '了解我情况的医护人员说可以'), on: pro, onTap: () => setState(() => pro = !pro)),
              ],
            ),
            Note(l('Then a 14-day wait. Nothing changes meanwhile, and you can cancel any time. After it, long fasts start again from zero.', '然后等待 14 天，期间一切照旧，随时可以取消。之后长时间断食要重新从零开始。')),
            Btn(
              l('Start the 14-day wait', '开始 14 天等待'),
              onTap: pro
                  ? () {
                      s.careWaitStart(k, _now());
                      Haptics.play('select');
                      _to('list');
                    }
                  : null,
            ),
            Btn(l('Not now', '先不用'), sec: true, onTap: () => _to('list')),
          ],
        );
    }
    // the list of answers
    final cur = s.careKeys, w = s.careOff, u = w == null ? s.careUndoOpen(now) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('Health answers', '健康回答'), lede: l('These keep Lightly gentle for you.', '这些回答让轻伴对你更温和。')),
        Group(
          children: [
            for (final key in ['preg', 'diab', 'ed', 'earlier'])
              if (key != 'earlier' || cur.contains(key))
                CheckRow(
                  key: ValueKey('care-$key'),
                  label: l(_careTxt[key]![0], _careTxt[key]![1]),
                  on: cur.contains(key),
                  onTap: () {
                    Haptics.play('light');
                    if (!cur.contains(key)) {
                      Haptics.play('warn');
                      return _to('confirm', key);
                    }
                    _to(careEase(key), key);
                  },
                ),
          ],
        ),
        if (w != null) ...[
          Note(l('Easing starts ${dateLbl((w['start'] as num).toInt() + careWait, zh)}. Nothing changes until then.', '放宽将在 ${dateLbl((w['start'] as num).toInt() + careWait, zh)} 开始，在此之前一切照旧。')),
          Btn(l('Cancel the wait', '取消等待'), sec: true, onTap: () => s.set(() => s.careOff = null)),
        ] else if (u != null) ...[
          Note(() {
            final until = (u['at'] as num).toInt() + careUndoMs, t = _careTxt[u['k']]!;
            return l(
              'Added by mistake? You can undo “${t[0]}” until ${dateLbl(until, zh)}, ${clockMs(until)}. Your plan goes back to how it was.',
              '点错了？可以在 ${dateLbl(until, zh)} ${clockMs(until)} 之前撤销“${t[1]}”，你的计划会恢复原样。',
            );
          }()),
          Btn(
            l('Undo', '撤销'),
            onTap: () {
              s.careUndoGo(_now());
              Haptics.play('select');
            },
          ),
        ] else
          Note(l('Tap an answer to add it. You will be asked to confirm. To change one you already have, tap it.', '点一个回答即可加入，加入前会请你确认。已有的回答，点一下可以调整。')),
        Btn(l('Done', '完成'), sec: true, onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// A round tick box and a label (the web app's .check).
class CheckRow extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const CheckRow({super.key, required this.label, required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    return Semantics(
      checked: on,
      child: Pressable(
        scale: 1,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? pal.tint : null,
                  border: Border.all(color: on ? pal.tint : pal.label3, width: 1.5),
                ),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 220),
                  opacity: on ? 1 : 0,
                  child: LineIcon(LineIcon.check, size: 14, stroke: 3, color: pal.onTint),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label, style: TextStyle(fontSize: 17, height: 1.3, color: pal.label)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The round warning mark above a step that is hard to undo: red, or amber for Care mode (with a short shake).
class WarnIcon extends StatefulWidget {
  final bool care;
  const WarnIcon({super.key, this.care = false});
  @override
  State<WarnIcon> createState() => _WarnIconState();
}

class _WarnIconState extends State<WarnIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 550));
  @override
  void initState() {
    super.initState();
    if (widget.care) Future.delayed(const Duration(milliseconds: 150), () => mounted ? _c.forward() : null);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 6, 0, 12),
      child: Center(
        child: AnimatedBuilder(
          animation: _c,
          builder: (c, child) {
            final t = _c.value, x = reduce || t == 0 || t == 1 ? 0.0 : 6 * (1 - t) * (t < .5 ? (t * 8 % 2 < 1 ? 1 : -1) : (t * 6 % 2 < 1 ? 1 : -1));
            return Transform.translate(offset: Offset(x, 0), child: child);
          },
          child: SizedBox(width: 56, height: 56, child: CustomPaint(painter: _Warn(widget.care ? const Color(0xFFB35C00) : const Color(0xFFC70012)))),
        ),
      ),
    );
  }
}

class _Warn extends CustomPainter {
  final Color c;
  _Warn(this.c);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 56);
    canvas.drawCircle(const Offset(28, 28), 28, Paint()..color = c);
    canvas.drawLine(
      const Offset(28, 15),
      const Offset(28, 32),
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(const Offset(28, 40), 2.6, Paint()..color = const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(_Warn o) => o.c != c;
}

Widget _ctrHead(BuildContext context, String title, String lede) {
  final pal = Palette.of(context);
  return Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
    child: Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: -.3, color: pal.label),
        ),
        const SizedBox(height: 4),
        Text(
          lede,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, height: 1.4, color: pal.label2),
        ),
      ],
    ),
  );
}

/// A button that is locked for 3 seconds (counting down), then must be held for 2 seconds (the web app's lockedHold).
class LockedHold extends StatefulWidget {
  final String label, ready;
  final Color color;
  final VoidCallback onDone;
  const LockedHold({super.key, required this.label, required this.ready, required this.color, required this.onDone});
  @override
  State<LockedHold> createState() => _LockedHoldState();
}

class _LockedHoldState extends State<LockedHold> with SingleTickerProviderStateMixin {
  int n = 3;
  Timer? _t;
  late final AnimationController _hold = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000))
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed) {
        Haptics.play('medium');
        widget.onDone();
      }
    });

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => n--);
      if (n <= 0) {
        t.cancel();
        Haptics.play('light');
      }
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context), on = n <= 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Semantics(
        button: true,
        enabled: on,
        label: on ? widget.ready : (zh ? '${widget.label}，$n 秒后可用' : '${widget.label}, available in $n seconds'),
        excludeSemantics: true,
        child: GestureDetector(
          onTapDown: on
              ? (_) {
                  Haptics.play('light');
                  _hold.forward(from: 0);
                }
              : null,
          onTapUp: (_) => _hold.isCompleted ? null : _hold.reverse(),
          onTapCancel: () => _hold.isCompleted ? null : _hold.reverse(),
          child: AnimatedBuilder(
            animation: _hold,
            builder: (c, _) => ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: 52,
                color: on ? widget.color : pal.fill2,
                child: Stack(
                  children: [
                    FractionallySizedBox(
                      widthFactor: _hold.value,
                      child: const ColoredBox(color: Color(0x47000000), child: SizedBox.expand()),
                    ),
                    Center(
                      child: Text(
                        !on ? '${widget.label} · $n' : (_hold.value > 0 ? (zh ? '继续按住…' : 'Keep holding…') : widget.ready),
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: on ? const Color(0xFFFFFFFF) : pal.label2, fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------- Erase everything ----------
String eraseLine(int n, int st, bool zh) {
  final en = <String>[if (n > 0) 'all $n ${n == 1 ? 'fast' : 'fasts'}', if (st > 0) 'your $st-day streak', 'your plan and settings'];
  final z = <String>[if (n > 0) '全部 $n 次断食记录', if (st > 0) '$st 天连续记录', '计划和设置'];
  return zh ? '你将失去${z.join('、')}。此操作无法撤销。' : 'You’ll lose ${en.join(', ')}. This can’t be undone.';
}

void eraseSheet(BuildContext context, Store s) => showSheet(context, (c) {
  final zh = Lang.of(c);
  String l(String en, String z) => zh ? z : en;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const WarnIcon(),
      _ctrHead(c, l('Are you sure?', '你确定吗？'), eraseLine(s.fasts.length, s.care ? 0 : s.curStreak(_now()), zh)),
      Btn(l('Cancel', '取消'), sec: true, onTap: () => Navigator.of(c).pop()),
      LockedHold(
        key: const ValueKey('eraseGo'),
        label: l('Erase everything', '清除所有数据'),
        ready: l('Hold to erase everything', '按住清除所有数据'),
        color: const Color(0xFFC70012),
        onDone: () {
          Navigator.of(c).pop();
          s.erase();
        },
      ),
    ],
  );
});

// ---------- About you, and the monthly weight check-in ----------
String uLbl(String u, bool zh) => u == 'kg'
    ? (zh ? '公斤' : 'kg')
    : u == 'lb'
    ? (zh ? '磅' : 'lb')
    : '斤';

void bodySheet(BuildContext context, Store s) {
  if (s.body == null) return;
  showSheet(
    context,
    (c) => ListenableBuilder(
      listenable: s,
      builder: (c, _) {
        final b = s.body, zh = Lang.of(c), pal = Palette.of(c);
        String l(String en, String z) => zh ? z : en;
        if (b == null) return const SizedBox.shrink();
        final u = b['unit'] as String? ?? 'kg', off = b['checkOff'] == true;
        String w(Object? kg) => '${kgTo((kg as num).toDouble(), u).round()} ${uLbl(u, zh)}';
        Widget bold(String label, String v) => ValueRow(
          label,
          trailing: Text(
            v,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: pal.label),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHead(l('About you', '关于你'), lede: l('Saved for your monthly check-ins. Private unless you turn on Compare with others.', '只用于你的每月记录。除非你打开“和其他人比较”，否则不会分享。')),
            Group(children: [bold(l('Age', '年龄'), '${b['age']}'), bold(l('Weight', '体重'), w(b['kg'])), if (b['goal'] != null) bold(l('Goal weight', '目标体重'), w(b['goal']))]),
            Group(
              children: [
                ValueRow(
                  l('Monthly weight check-in', '每月体重记录'),
                  trailing: CupertinoSwitch(
                    key: const ValueKey('bodyCheck'),
                    value: !off,
                    activeTrackColor: pal.tint,
                    inactiveTrackColor: pal.fill2,
                    onChanged: (v) {
                      Haptics.play('select');
                      s.setWeightCheck(v);
                    },
                  ),
                ),
              ],
            ),
            if (!s.care && !off) ...[
              Group(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                children: [
                  ValueRow(
                    l('Compare with others', '和其他人比较'),
                    trailing: CupertinoSwitch(
                      value: false,
                      activeTrackColor: pal.tint,
                      inactiveTrackColor: pal.fill2,
                      onChanged: (v) {
                        Toast.show(c, l('Sign in first, so your change counts once.', '请先登录，这样你的变化只算一次。'));
                      },
                    ),
                  ),
                ],
              ),
              Note(l('Only your change in percent, no name, at day 30, 60 and 90. Needs an account.', '只分享体重变化的百分比，不带名字，在第 30、60、90 天。需要账号。')),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Pressable(
                scale: .97,
                onTap: () {
                  Navigator.of(c).pop();
                  s.set(() => s.body = null);
                },
                child: Container(
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: pal.red.withValues(alpha: .1), borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    l('Remove them', '删除'),
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: pal.red),
                  ),
                ),
              ),
            ),
            Btn(l('Done', '完成'), sec: true, onTap: () => Navigator.of(c).pop()),
          ],
        );
      },
    ),
  );
}

/// Monthly weight check-in turned on without a saved weight: the same two questions as setup's "Your starting point".
void startSheet(BuildContext context, Store s) => showSheet(context, (c) => _Start(s: s));

class _Start extends StatefulWidget {
  final Store s;
  const _Start({required this.s});
  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> {
  int age = 30;
  double kg = 70;
  late String unit = Lang.of(context) ? 'jin' : (ui.PlatformDispatcher.instance.locale.toLanguageTag().startsWith('en-US') ? 'lb' : 'kg');
  String? open; // the wheel that is open: age or wt

  static const _range = {'kg': (30, 250), 'lb': (70, 420), 'jin': (70, 420)};

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context);
    String l(String en, String z) => zh ? z : en;
    final r = _range[unit]!, shown = kgTo(kg, unit).round().clamp(r.$1, r.$2);
    Widget field(String id, String label, String value, List<String> opts, int sel, ValueChanged<int> on) => Column(
      children: [
        Pressable(
          key: ValueKey('bs-$id'),
          scale: 1,
          onTap: () => setState(() => open = open == id ? null : id),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(label, style: TextStyle(fontSize: 17, color: pal.label)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: open == id ? pal.fill2 : pal.fill, borderRadius: BorderRadius.circular(8)),
                    child: Text(
                      value,
                      style: TextStyle(fontSize: 17, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 400),
          curve: _spr,
          alignment: Alignment.topCenter,
          child: open == id
              ? SizedBox(
                  height: 180,
                  child: OneWheel(key: ValueKey('w-$id-$unit'), items: opts, sel: sel, onChanged: on),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('Your starting point', '你的起点'), lede: l('Each month we check in and show your trend. Only you see it.', '每月回顾一次，带你看趋势。只有你能看到。')),
        Group(
          children: [
            field('age', l('Age', '年龄'), zh ? '$age 岁' : '$age', [for (var i = 13; i <= 90; i++) zh ? '$i 岁' : '$i'], age - 13, (i) => setState(() => age = 13 + i)),
            field(
              'wt',
              l('Weight now', '现在的体重'),
              '$shown ${uLbl(unit, zh)}',
              [for (var i = r.$1; i <= r.$2; i++) '$i ${uLbl(unit, zh)}'],
              shown - r.$1,
              (i) => setState(() => kg = toKg((r.$1 + i).toDouble(), unit)),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Seg(
            labels: [
              for (final u in ['kg', 'lb', 'jin']) uLbl(u, zh),
            ],
            selected: ['kg', 'lb', 'jin'].indexOf(unit),
            onTap: (i) => setState(() => unit = ['kg', 'lb', 'jin'][i]),
          ),
        ),
        Btn(
          l('Save', '保存'),
          onTap: () {
            if (!weightFit(age: age, kg: kg)) return Toast.show(context, l('Monthly check-ins are for adults.', '每月回顾只面向成年人。'));
            widget.s.set(() => widget.s.body = {'age': age, 'kg': (kg * 10).round() / 10, 'unit': unit, 'at': _now()});
            Haptics.play('success');
            Navigator.of(context).pop();
          },
        ),
        Btn(l('Not now', '暂不'), sec: true, onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}

// ---------- wheels ----------
/// One wheel of choices. It keeps its own scroll position, so the screen redrawing behind it never makes it jump.
class OneWheel extends StatefulWidget {
  final List<String> items;
  final int sel;
  final ValueChanged<int> onChanged;
  const OneWheel({super.key, required this.items, required this.sel, required this.onChanged});
  @override
  State<OneWheel> createState() => _OneWheelState();
}

class _OneWheelState extends State<OneWheel> {
  late final FixedExtentScrollController _c = FixedExtentScrollController(initialItem: widget.sel);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    return CupertinoTheme(
      data: CupertinoThemeData(brightness: pal.dark ? Brightness.dark : Brightness.light),
      child: CupertinoPicker(
        itemExtent: 36,
        scrollController: _c,
        onSelectedItemChanged: (i) {
          Haptics.play('select');
          widget.onChanged(i);
        },
        children: [
          for (final t in widget.items)
            Center(
              child: Text(
                t,
                style: TextStyle(fontSize: 19, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ),
        ],
      ),
    );
  }
}

/// Hours and minutes ('HH:MM'), both looping, like the web app's time wheel.
class HourMinuteWheel extends StatefulWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const HourMinuteWheel({super.key, required this.value, required this.onChanged});
  @override
  State<HourMinuteWheel> createState() => _HourMinuteWheelState();
}

class _HourMinuteWheelState extends State<HourMinuteWheel> {
  late int h = int.parse(widget.value.split(':')[0]), m = int.parse(widget.value.split(':')[1]);
  late final _hc = FixedExtentScrollController(initialItem: h), _mc = FixedExtentScrollController(initialItem: m);
  static String _two(int n) => n.toString().padLeft(2, '0');

  @override
  void dispose() {
    _hc.dispose();
    _mc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    final st = TextStyle(fontSize: 19, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]);
    Widget col(String k, FixedExtentScrollController c, int n, ValueChanged<int> on) => Expanded(
      child: CupertinoPicker(
        key: ValueKey(k),
        itemExtent: 36,
        looping: true,
        scrollController: c,
        onSelectedItemChanged: (i) {
          Haptics.play('select');
          on(i % n);
          widget.onChanged('${_two(h)}:${_two(m)}');
        },
        children: [for (var i = 0; i < n; i++) Center(child: Text(_two(i), style: st))],
      ),
    );
    return CupertinoTheme(
      data: CupertinoThemeData(brightness: pal.dark ? Brightness.dark : Brightness.light),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(children: [col('wh', _hc, 24, (x) => h = x), col('wm', _mc, 60, (x) => m = x)]),
      ),
    );
  }
}
