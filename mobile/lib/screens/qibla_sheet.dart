// Qibla (0.189.0, step 5 of 7): the web app's qiblaSheet (0.122.0) on the phone's own compass, plus a way for phones
// whose compass is missing or disturbed: the sun or the moon as the pointer (the research of 2026-12-09; Tengbo: "Qibla
// sun way + gyroscope YES"). With a gyroscope the person faces the sun once and the dial then turns with the phone.
// Opened from the Prayer times sheet. Worked out on the phone from the place; nothing is stored and nothing leaves it.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';

import '../core/qibla.dart';
import '../core/sun.dart';
import '../core/search.dart';
import '../native/compass.dart';
import '../native/haptics.dart';
import '../state/store.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import 'me_sheets.dart' show placeSheet;
import 'today.dart' show TodayScreen;

const _pts = <String, (String, String)>{
  'n': ('north', '北'),
  'nne': ('north-northeast', '东北偏北'),
  'ne': ('northeast', '东北'),
  'ene': ('east-northeast', '东北偏东'),
  'e': ('east', '东'),
  'ese': ('east-southeast', '东南偏东'),
  'se': ('southeast', '东南'),
  'sse': ('south-southeast', '东南偏南'),
  's': ('south', '南'),
  'ssw': ('south-southwest', '西南偏南'),
  'sw': ('southwest', '西南'),
  'wsw': ('west-southwest', '西南偏西'),
  'w': ('west', '西'),
  'wnw': ('west-northwest', '西北偏西'),
  'nw': ('northwest', '西北'),
  'nnw': ('north-northwest', '西北偏北'),
};

String qbPoint(double deg, bool zh) {
  final p = _pts[compassPoint(deg)]!;
  return zh ? p.$2 : p.$1;
}

/// "139° · southeast", the Prayer times row's value.
String qbDir(double deg, bool zh) => '${deg.round()}° · ${qbPoint(deg, zh)}';

String qbKm(double km) {
  final k = km < 100 ? km.round() : (km / 10).round() * 10;
  return k.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
}

/// A place known only from the time zone can be hundreds of km off.
bool qbRough(Place? p) => p == null || p.key == 'zone' || (p.key == 'here' && (p.lat == null || hereStale(p)));

/// The sun or moon to point with, when one is up and low enough to face: ('sun'|'moon', azimuth), or null.
/// [why] says 'high' when the sun is too near overhead to show a direction.
({String body, double az})? qbSky(double lat, double lon, int at) {
  final s = sunAzAlt(lat, lon, at);
  if (s.alt > 1) return s.alt < 65 ? (body: 'sun', az: s.az) : null;
  final m = moonAzAlt(lat, lon, at);
  if (m.alt > 3 && m.alt < 65) return (body: 'moon', az: m.az);
  return null;
}

/// "Face the sun, then turn 32° to your right."
String qbSkySay(String body, double turn, bool zh) {
  final b = body == 'sun' ? (zh ? '太阳' : 'the sun') : (zh ? '月亮' : 'the moon');
  final n = turn.abs().round();
  if (n <= 3) return zh ? '面向$b，礼拜朝向就在那个方向。' : 'Face $b. The Qibla is right there.';
  if (n >= 177) return zh ? '背对$b，礼拜朝向就在你前面。' : 'Turn your back to $b. The Qibla is straight ahead.';
  return zh ? '面向$b，再向${turn > 0 ? '右' : '左'}转 $n°。' : 'Face $b, then turn $n° to your ${turn > 0 ? 'right' : 'left'}.';
}

void qiblaSheet(BuildContext context, Store s) {
  Haptics.play('light');
  showSheet(context, (c) => QiblaView(s: s));
}

class QiblaView extends StatefulWidget {
  final Store s;
  const QiblaView({super.key, required this.s});
  @override
  State<QiblaView> createState() => _QiblaViewState();
}

class _QiblaViewState extends State<QiblaView> with SingleTickerProviderStateMixin {
  ({bool mag, bool gyro})? _has;
  StreamSubscription<Heading>? _sub;
  String _mode = 'mag'; // 'mag' the compass, 'sky' the sun or moon
  double? _head; // where the phone points, degrees from TRUE north
  double? _shown; // the dial's eased heading
  double? _base; // gyro mode: the reading when the person faced the sun or moon
  String? _baseBody;
  double _baseAz = 0;
  bool _aligned = false;
  int _acc = 3;
  bool _flat = true, _late = false, _face = false;
  Timer? _lateT, _tick;
  late final Ticker _ease;

  Store get s => widget.s;

  @override
  void initState() {
    super.initState();
    _ease = createTicker((_) => _step());
    // the sun and moon move, and the "no compass" moment comes after a short wait
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _mode == 'sky') setState(() {});
    });
    Compass.has().then((h) {
      if (!mounted) return;
      setState(() => _has = h);
      if (h.mag) {
        _watchMag();
      } else {
        _mode = 'sky';
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _lateT?.cancel();
    _tick?.cancel();
    _ease.dispose();
    super.dispose();
  }

  ({double lat, double lon, double deg, double km, double dec}) _info(int now) {
    final pi = placeInfo(s.place, now), q = qibla(pi.lat, pi.lon);
    return (lat: pi.lat, lon: pi.lon, deg: q.deg, km: q.km, dec: magDecl(pi.lat, pi.lon, decYear(now)));
  }

  void _watchMag() {
    _sub?.cancel();
    _mode = 'mag';
    _head = _shown = null;
    _late = false;
    _aligned = false;
    _lateT?.cancel();
    _lateT = Timer(const Duration(milliseconds: 1600), () {
      if (!mounted || _head != null) return;
      // no reading: the compass is missing or asleep, so the sun or moon takes over
      setState(() {
        _late = true;
        _mode = 'sky';
      });
    });
    final dec = _info(TodayScreen.clock()).dec;
    _sub = Compass.watch('mag').listen((r) {
      if (!mounted || _mode != 'mag') return;
      _acc = r.acc;
      _flat = r.flat;
      _head = ((r.h + dec) % 360 + 360) % 360;
      _kick();
    });
  }

  /// Gyro mode: the person faces the sun or moon now; from here the gyroscope's turns move the dial.
  void _alignSky(({String body, double az}) sky) {
    Haptics.play('medium');
    _sub?.cancel();
    _base = null;
    _baseBody = sky.body;
    _baseAz = sky.az;
    _aligned = true;
    _head = _shown = sky.az;
    _sub = Compass.watch('gyro').listen((r) {
      if (!mounted || !_aligned) return;
      _base ??= r.h;
      _flat = r.flat;
      _acc = 3;
      _head = ((_baseAz + r.h - _base!) % 360 + 360) % 360;
      _kick();
    });
    setState(() {});
  }

  void _kick() {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_shown == null || still) {
      setState(() => _shown = _head);
      return;
    }
    if (!_ease.isActive) _ease.start();
  }

  void _step() {
    final h = _head, sh = _shown;
    if (h == null || sh == null) return _ease.stop();
    final d = turnBy(h, sh);
    setState(() => _shown = (((sh + d * .25) % 360) + 360) % 360);
    if (d.abs() <= .2) _ease.stop();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: s, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), now = TodayScreen.clock();
    String l(String en, String z) => zh ? z : en;
    final q = _info(now), here = q.km < 1, rough = !here && qbRough(s.place), sky = qbSky(q.lat, q.lon, now);
    final skyName = sky == null ? '' : (sky.body == 'sun' ? l('the sun', '太阳') : l('the moon', '月亮'));
    final live = !here && _shown != null && (_mode == 'mag' || _aligned);
    final rel = live ? turnBy(q.deg, _shown!) : (sky != null && _mode == 'sky' ? turnBy(q.deg, sky.az) : 0.0);
    // hysteresis: in at 3 degrees, out past 6, and one soft buzz on the way in
    final was = _face;
    _face = live && (was ? rel.abs() <= 6 : rel.abs() <= 3);
    if (_face && !was) Haptics.play('medium');
    final dial = here ? 0.0 : (live ? _shown! : (_mode == 'sky' && sky != null ? sky.az : 0.0));
    final still = !live && !(_mode == 'sky' && sky != null);
    final dir = qbPoint(q.deg, zh), deg = q.deg.round();
    final wait = _has == null || (_mode == 'mag' && !_late && _head == null);
    String foot;
    if (here) {
      foot = l('You’re at the Kaaba.', '你就在天房旁。');
    } else if (live && !_flat) {
      foot = l('Hold the phone flat.', '把手机放平。');
    } else if (live && _mode == 'mag' && _acc < 2) {
      foot = l('Move your phone in a figure 8 to steady the compass.', '把手机在空中画个 8 字，让指南针更准。');
    } else if (live) {
      foot =
          (_face ? l('A soft buzz when you face it. ', '对准时会轻轻振动。') : '') +
          (_mode == 'mag'
              ? l('Hold the phone flat, away from metal.', '把手机放平，远离金属。')
              : l('Keep turning slowly. If it drifts, face $skyName again.', '慢慢转动。如果有偏差，再面向$skyName一次。'));
    } else if (_mode == 'sky' && sky != null) {
      foot = qbSkySay(sky.body, rel, zh);
    } else if (wait) {
      foot = l('Hold the phone flat, away from metal.', '把手机放平，远离金属。');
    } else {
      foot = l('No compass on this phone. Face $dir, $deg° from north.', '这台手机没有指南针。请面向$dir，从正北顺时针 $deg°。');
    }
    final say = here
        ? foot
        : _face
        ? l('Facing the Qibla', '已对准礼拜朝向')
        : still
        ? l('Qibla $deg°, $dir', '礼拜朝向 $deg°，$dir')
        : (rel > 0 ? l('Turn right ${rel.abs().round()}°', '向右转 ${rel.abs().round()}°') : l('Turn left ${rel.abs().round()}°', '向左转 ${rel.abs().round()}°'));
    final w = math.min(300.0, MediaQuery.sizeOf(context).width * .78);
    final canSky = sky != null && !here;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(l('Qibla', '礼拜朝向')),
        Center(
          child: Semantics(
            key: const ValueKey('qbDial'),
            label: say,
            liveRegion: true,
            child: SizedBox(
              width: w,
              height: w,
              child: CustomPaint(
                painter: _DialP(
                  pal: pal,
                  zh: zh,
                  qdeg: q.deg,
                  head: dial,
                  rel: rel,
                  still: still || here,
                  face: _face,
                  body: (_mode == 'sky' || _aligned) && !here ? (sky ?? (_aligned ? (body: _baseBody ?? 'sun', az: _baseAz) : null)) : null,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 6, 24, 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Text(
              foot,
              key: const ValueKey('qbFoot'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, height: 1.35, color: pal.label2),
            ),
          ),
        ),
        // the sun way with a gyroscope: face it once, then the dial turns with the phone
        if (_mode == 'sky' && canSky && _has?.gyro == true && !_aligned)
          Btn(
            sky.body == 'sun' ? l('I’m facing the sun', '我已面向太阳') : l('I’m facing the moon', '我已面向月亮'),
            key: const ValueKey('qbAlign'),
            onTap: () => _alignSky(sky),
          ),
        if (_mode == 'sky' && _aligned && canSky)
          Btn(l('Face $skyName again', '再面向$skyName一次'), key: const ValueKey('qbRealign'), sec: true, onTap: () => _alignSky(sky)),
        if (_mode == 'mag' && canSky && !here && _head != null && _acc < 2)
          Btn(
            sky.body == 'sun' ? l('Use the sun instead', '改用太阳') : l('Use the moon instead', '改用月亮'),
            key: const ValueKey('qbUseSky'),
            quiet: true,
            onTap: () {
              Haptics.play('select');
              _sub?.cancel();
              setState(() {
                _mode = 'sky';
                _aligned = false;
                _head = _shown = null;
              });
            },
          ),
        if (_mode == 'sky' && _has?.mag == true && !here)
          Btn(
            l('Use the compass', '改用指南针'),
            key: const ValueKey('qbUseMag'),
            quiet: true,
            onTap: () {
              Haptics.play('select');
              setState(_watchMag);
            },
          ),
        if (rough)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Container(
              key: const ValueKey('qbRough'),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l('Only roughly placed', '位置只是大概'),
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: pal.label),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l(
                      'Your place comes from the time zone (${placeName(s.place, zh)}), so this can be a few degrees off.',
                      '位置是按时区推算的（${placeName(s.place, zh)}），方向可能差几度。',
                    ),
                    style: TextStyle(fontSize: 15, height: 1.4, color: pal.label2),
                  ),
                  const SizedBox(height: 12),
                  Pressable(
                    key: const ValueKey('qbPlace'),
                    scale: .97,
                    onTap: () => placeSheet(context, s),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(999)),
                      child: Text(
                        l('Set your location', '设置位置'),
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: pal.label),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Group(
          children: [
            ValueRow(l('Qibla', '礼拜朝向'), key: const ValueKey('qbV'), value: qbDir(q.deg, zh)),
            ValueRow(
              l('Mecca', '麦加'),
              key: const ValueKey('qbKm'),
              value: here ? l('You’re here', '你就在这里') : l('${qbKm(q.km)} km away', '距离 ${qbKm(q.km)} 公里'),
            ),
          ],
        ),
        Btn(l('Done', '完成'), sec: true, onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// The dial, the web app's 340 x 340 compass: ticks every 5 degrees, N E S W, the Kaaba on the outer ring at the Qibla,
/// a pointer at the top for where the phone points, and a gold arc from there to the Kaaba. [head] turns the dial so the
/// top is where the phone points. [still]: north up with a gold arrow to the Qibla. [body]: the sun or moon on the ring.
class _DialP extends CustomPainter {
  final Palette pal;
  final bool zh, still, face;
  final double qdeg, head, rel;
  final ({String body, double az})? body;
  _DialP({required this.pal, required this.zh, required this.qdeg, required this.head, required this.rel, required this.still, required this.face, this.body});

  static const c = 170.0, r = 118.0;
  static const gold = Color(0xFFFFCC00);

  Offset _pt(double a, double rr) => Offset(c + rr * math.sin(a * math.pi / 180), c - rr * math.cos(a * math.pi / 180));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 340);
    Paint st(Color col, double w) => Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    if (face) canvas.drawCircle(const Offset(c, c), r - 2, Paint()..color = gold.withValues(alpha: .1));
    canvas.drawCircle(const Offset(c, c), r + 22, face ? st(gold, 5) : st(pal.fill2, 1.5));
    // the arc from the top (where the phone points) to the Kaaba
    if (!still && !face && rel.abs() > .5) {
      final p = Path(), n = math.max(2, (rel.abs() / 3).round());
      for (var i = 0; i <= n; i++) {
        final q = _pt(rel * i / n, r + 22);
        i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(p, st(gold.withValues(alpha: .85), 5));
    }
    canvas.save();
    canvas.translate(c, c);
    canvas.rotate(-head * math.pi / 180);
    canvas.translate(-c, -c);
    for (var i = 0; i < 360; i += 5) {
      final big = i % 30 == 0;
      canvas.drawLine(_pt(i.toDouble(), r), _pt(i.toDouble(), r - (big ? 14 : 7)), big ? st(pal.label, 2) : st(pal.label3, 1.2));
    }
    for (final (a, en, z) in const [(0.0, 'N', '北'), (90.0, 'E', '东'), (180.0, 'S', '南'), (270.0, 'W', '西')]) {
      final p = _pt(a, r - 32);
      final tp = TextPainter(
        text: TextSpan(
          text: zh ? z : en,
          style: TextStyle(fontSize: 19, fontWeight: a == 0 ? FontWeight.w700 : FontWeight.w500, color: a == 0 ? const Color(0xFFE0453A) : pal.label2),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(a * math.pi / 180);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
    // the sun or moon on the ring
    final b = body;
    if (b != null) {
      final p = _pt(b.az, r + 22);
      if (b.body == 'sun') {
        canvas.drawCircle(p, 15, Paint()..color = const Color(0xFFF5B83D).withValues(alpha: .25));
        canvas.drawCircle(p, 10, Paint()..color = const Color(0xFFF5B83D));
      } else {
        canvas.drawCircle(p, 14, Paint()..color = const Color(0xFFE8E4D8).withValues(alpha: .3));
        canvas.drawCircle(p, 9.5, Paint()..color = pal.dark ? const Color(0xFFE8E4D8) : const Color(0xFF8E8EA0));
      }
    }
    // the Kaaba: a dark cube with its gold band, square to the line from the centre
    final k = _pt(qdeg, r + 22);
    canvas.save();
    canvas.translate(k.dx, k.dy);
    canvas.rotate(qdeg * math.pi / 180);
    final box = RRect.fromRectAndRadius(const Rect.fromLTWH(-10, -10, 20, 20), const Radius.circular(3));
    canvas.drawRRect(box, Paint()..color = const Color(0xFF2C2C2E));
    canvas.drawRect(const Rect.fromLTWH(-10, -5, 20, 3.2), Paint()..color = const Color(0xFFE6B422));
    canvas.drawRRect(box, st(face ? gold : const Color(0x40FFFFFF), 1.5));
    canvas.restore();
    canvas.restore();
    if (still) {
      // north up and a still arrow to the Qibla
      canvas.drawLine(const Offset(c, c), _pt(qdeg, r - 46), st(gold, 5));
      canvas.drawCircle(const Offset(c, c), 6, Paint()..color = gold);
      return;
    }
    // where the phone points
    final ptr = Path()
      ..moveTo(c - 8, c - r - 50)
      ..lineTo(c + 8, c - r - 50)
      ..lineTo(c, c - r - 38)
      ..close();
    canvas.drawPath(ptr, Paint()..color = face ? gold : pal.label);
    final big = face ? (zh ? '对准了' : 'Facing') : '${rel.abs().round()}°';
    final sm = face ? (zh ? '礼拜朝向' : 'the Qibla') : (rel > 0 ? (zh ? '向右转' : 'Turn right') : (zh ? '向左转' : 'Turn left'));
    final t1 = TextPainter(
      text: TextSpan(
        text: big,
        style: TextStyle(
          fontSize: face ? 30 : 46,
          fontWeight: face ? FontWeight.w700 : FontWeight.w600,
          color: pal.label,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    t1.paint(canvas, Offset(c - t1.width / 2, c + 8 - t1.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
    final t2 = TextPainter(
      text: TextSpan(
        text: sm,
        style: TextStyle(fontSize: 17, color: pal.label2),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    t2.paint(canvas, Offset(c - t2.width / 2, c + 36 - t2.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
  }

  @override
  bool shouldRepaint(_DialP o) =>
      o.head != head ||
      o.rel != rel ||
      o.still != still ||
      o.face != face ||
      o.qdeg != qdeg ||
      o.pal.dark != pal.dark ||
      o.zh != zh ||
      o.body?.az != body?.az ||
      o.body?.body != body?.body;
}
