import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../brand/brand.g.dart';
import '../core/core.dart';
import '../native/haptics.dart';
import '../state/store.dart';
import '../ui/disc.dart';
import '../ui/l10n.dart';
import 'phone_check.dart';

/// A first, plain Today: the timer works and is kept on the phone, so the build can be tried on a real phone.
/// The real Today (sky, sun and moon, all states) is built from the creative team's final design.
class TodayScreen extends StatefulWidget {
  final Store store;
  const TodayScreen({super.key, required this.store});
  @override
  State<TodayScreen> createState() => _TodayState();
}

class _TodayState extends State<TodayScreen> with SingleTickerProviderStateMixin {
  Timer? _tick;
  late final AnimationController _hold = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _end();
    });
  Store get s => widget.store;
  int get now => DateTime.now().millisecondsSinceEpoch;

  @override
  void initState() {
    super.initState();
    // repaint on each real second, so the digits change exactly when the clock does
    void schedule() {
      final ms = 1000 - DateTime.now().millisecond;
      _tick = Timer(Duration(milliseconds: ms), () {
        if (!mounted) return;
        setState(() {});
        schedule();
      });
    }

    schedule();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _hold.dispose();
    super.dispose();
  }

  void _start() {
    Haptics.play('medium');
    s.start(now);
  }

  void _end() {
    _hold.reset();
    final f = s.end(now);
    if (f == null) return;
    Haptics.play(isDone(f) ? 'success' : 'medium');
    final h = hours(f);
    showCupertinoDialog(
      context: context,
      builder: (c) => CupertinoAlertDialog(
        title: Text(isDone(f) ? L(c, 'Goal reached', '目标达成') : L(c, 'Fast ended', '断食结束')),
        content: Text(L(c, 'You fasted ${_hm(h)}.', '你断食了 ${_hmZh(h)}。')),
        actions: [CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(c), child: Text(L(c, 'Done', '完成')))],
      ),
    );
  }

  /// The same end, for screen readers and switch access: a hold cannot be done there, so it asks once instead.
  void _endAsk() {
    showCupertinoDialog(
      context: context,
      builder: (c) => CupertinoAlertDialog(
        title: Text(L(c, 'End this fast?', '结束这次断食？')),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(c), child: Text(L(c, 'Keep going', '继续'))),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              Navigator.pop(c);
              _end();
            },
            child: Text(L(c, 'End fast', '结束断食')),
          ),
        ],
      ),
    );
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
  static String _hms(int ms) {
    final t = (ms.abs() / 1000).floor();
    return '${t ~/ 3600}:${_two(t % 3600 ~/ 60)}:${_two(t % 60)}';
  }

  static String _hm(double h) => '${h.floor()} h ${((h - h.floor()) * 60).floor()} min';
  static String _hmZh(double h) => '${h.floor()} 小时 ${((h - h.floor()) * 60).floor()} 分钟';

  void _plans() {
    Haptics.play('light');
    showCupertinoModalPopup(
      context: context,
      builder: (c) {
        final rows = <Widget>[];
        for (final p in plans) {
          final zh = Lang.of(c);
          String? note;
          var enabled = true;
          if (p.long) {
            final r = longStatus(p.fast, s.profile, LongState(fasts: s.fasts), now);
            if (r.st == 'hidden') continue;
            if (r.st != 'ok') {
              enabled = false;
              note = r.st == 'locked' ? (r.label ?? '') : L(c, 'Rest first', '先休息');
            }
          } else {
            final r = planStatus(p.id, s.profile, s.fasts);
            if (r.st == 'hidden') continue;
            if (r.st == 'locked') {
              enabled = false;
              note = planStatusLabel(r);
            } else if (r.st == 'soft') {
              note = L(c, 'Start lower and step up', '先从短一点的开始');
            }
          }
          final label = '${zh ? p.zh : p.name} · ${planLabel(p.custom ? planById('custom', s.customH) : p)}';
          rows.add(
            CupertinoActionSheetAction(
              isDefaultAction: p.id == s.planId,
              onPressed: () {
                if (!enabled) {
                  Haptics.play('nope');
                  return;
                }
                Navigator.pop(c);
                Haptics.play(p.long ? 'warn' : 'select');
                s.choosePlan(p.id);
              },
              child: Column(
                children: [
                  Text(label, style: TextStyle(color: enabled ? null : CupertinoColors.inactiveGray)),
                  if (note != null) Text(note, style: const TextStyle(fontSize: 13, color: CupertinoColors.systemGrey)),
                ],
              ),
            ),
          );
        }
        return CupertinoActionSheet(
          title: Text(L(c, 'Choose a plan', '选择计划')),
          actions: rows,
          cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(c), child: Text(L(c, 'Cancel', '取消'))),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final fasting = s.curStart != null;
    final goalMs = (s.curGoalH * H).round();
    final elapsed = fasting ? now - s.curStart! : 0;
    final progress = fasting ? elapsed / goalMs : 0.0;
    final reached = fasting && elapsed >= goalMs;
    final big = !fasting
        ? _hms(s.plan.fast * H)
        : reached
        ? _hms(elapsed)
        : s.showLeft
        ? _hms(goalMs - elapsed)
        : _hms(elapsed);
    final caption = !fasting
        ? L(context, s.fasts.isEmpty ? 'First fast' : 'Ready', s.fasts.isEmpty ? '第一次断食' : '准备好了')
        : reached
        ? L(context, 'Goal reached', '目标达成')
        : s.showLeft
        ? L(context, 'Time left', '剩余时间')
        : L(context, 'Fasting for', '已断食');
    const ink = CupertinoColors.white;
    final ink2 = const Color(0xCCEBEBF5);
    final streakN = careOn(s.profile) ? null : streak(s.fasts, const [], now);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0x00000000),
        systemNavigationBarColor: Color(0x00000000),
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarIconBrightness: Brightness.light,
        // no grey veil behind the 3-button bar: the sky runs to the very bottom edge
        systemNavigationBarContrastEnforced: false,
        systemStatusBarContrastEnforced: false,
      ),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [SkyColors.night, Color(0xFF1A2250)]),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.screenMargin),
            child: Column(
              children: [
                Row(
                  children: [
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(44, 44),
                      onPressed: _plans,
                      child: Text(
                        '${Lang.of(context) ? s.plan.zh : s.plan.name} · ${planLabel(s.plan)}',
                        style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const Spacer(),
                    Semantics(
                      label: L(context, 'Phone check', '手机检查'),
                      button: true,
                      child: CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(44, 44),
                        onPressed: () => Navigator.of(context).push(CupertinoPageRoute(builder: (_) => PhoneCheck(store: s))),
                        child: const Icon(CupertinoIcons.slider_horizontal_3, color: ink),
                      ),
                    ),
                  ],
                ),
                const Spacer(flex: 2),
                Disc(progress: progress, lit: LightColors.moon, unlit: const Color(0x1AFFFFFF), rim: const Color(0x47FFFFFF)),
                const Spacer(),
                Text(
                  caption,
                  style: TextStyle(color: ink2, fontSize: 15, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: fasting && !reached
                      ? () {
                          Haptics.play('light');
                          s.toggleShowLeft();
                        }
                      : null,
                  child: Text(
                    big,
                    style: TextStyle(
                      color: fasting ? ink : ink.withValues(alpha: .55),
                      fontSize: 64,
                      fontWeight: FontWeight.w300,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (streakN != null && streakN > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(L(context, '$streakN-day streak', '连续 $streakN 天'), style: TextStyle(color: ink2, fontSize: 15)),
                  ),
                const Spacer(flex: 3),
                if (!fasting)
                  SizedBox(
                    width: double.infinity,
                    child: CupertinoButton(
                      color: DarkColors.tint,
                      borderRadius: BorderRadius.circular(Radii.pill),
                      onPressed: _start,
                      child: Text(
                        L(context, 'Start fast', '开始断食'),
                        style: const TextStyle(color: DarkColors.onTint, fontSize: 17, fontWeight: FontWeight.w600),
                      ),
                    ),
                  )
                else
                  Semantics(
                    button: true,
                    label: L(context, 'End fast', '结束断食'),
                    onTap: _endAsk,
                    excludeSemantics: true,
                    child: GestureDetector(
                      onTapDown: (_) {
                        Haptics.play('light');
                        _hold.forward();
                      },
                      onTapUp: (_) => _hold.reverse(),
                      onTapCancel: () => _hold.reverse(),
                      child: AnimatedBuilder(
                        animation: _hold,
                        builder: (c, _) => Container(
                          height: 50,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(Radii.pill),
                            color: const Color(0x8C282C46),
                            border: Border.all(color: const Color(0x47FFFFFF)),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Positioned.fill(
                                child: FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: _hold.value,
                                  child: Container(color: const Color(0x33FFFFFF)),
                                ),
                              ),
                              Text(
                                L(c, 'Hold to end', '按住结束'),
                                style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
