// The month's western star sign for a Friends group (the web app's js/zodiac.js). It follows the usual tropical dates and the
// person's own local date. Every sign has ten slots along its figure, in the order people join (you first), and an engraved
// figure (assets/sky/*.webp, from Sidney Hall's Urania's Mirror, 1825, public domain).
import 'dart:math' as math;
import 'now.dart';

class Sign {
  final String k, en, zh;
  final List<String> el;
  final List<int> from, to; // [month, day], inclusive; Capricorn wraps the new year
  const Sign(this.k, this.en, this.zh, this.el, this.from, this.to);
}

const signs = [
  Sign('capricorn', 'Capricorn', '摩羯座', ['Earth', '土象'], [12, 22], [1, 19]),
  Sign('aquarius', 'Aquarius', '水瓶座', ['Air', '风象'], [1, 20], [2, 18]),
  Sign('pisces', 'Pisces', '双鱼座', ['Water', '水象'], [2, 19], [3, 20]),
  Sign('aries', 'Aries', '白羊座', ['Fire', '火象'], [3, 21], [4, 19]),
  Sign('taurus', 'Taurus', '金牛座', ['Earth', '土象'], [4, 20], [5, 20]),
  Sign('gemini', 'Gemini', '双子座', ['Air', '风象'], [5, 21], [6, 20]),
  Sign('cancer', 'Cancer', '巨蟹座', ['Water', '水象'], [6, 21], [7, 22]),
  Sign('leo', 'Leo', '狮子座', ['Fire', '火象'], [7, 23], [8, 22]),
  Sign('virgo', 'Virgo', '处女座', ['Earth', '土象'], [8, 23], [9, 22]),
  Sign('libra', 'Libra', '天秤座', ['Air', '风象'], [9, 23], [10, 22]),
  Sign('scorpio', 'Scorpio', '天蝎座', ['Water', '水象'], [10, 23], [11, 21]),
  Sign('sagittarius', 'Sagittarius', '射手座', ['Fire', '火象'], [11, 22], [12, 21]),
];

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "2026-11-08" -> the sign that month and day fall in.
Sign signAt(String day) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(day);
  final now = Now.dt();
  final mo = m == null ? now.month : int.parse(m[2]!), d = m == null ? now.day : int.parse(m[3]!);
  final v = mo * 100 + d;
  for (final s in signs) {
    final a = s.from[0] * 100 + s.from[1], b = s.to[0] * 100 + s.to[1];
    if (a <= b ? (v >= a && v <= b) : (v >= a || v <= b)) return s;
  }
  return signs[0];
}

String signName(Sign s, bool zh) => zh ? s.zh : s.en;
String signRange(Sign s, bool zh) => zh
    ? '${s.from[0]}月${s.from[1]}日 – ${s.to[0]}月${s.to[1]}日'
    : '${_mon[s.from[0] - 1]} ${s.from[1]} – ${_mon[s.to[0] - 1]} ${s.to[1]}';

/// "Oct 23 – Nov 21 · Water"
String signCaption(Sign s, bool zh) => '${signRange(s, zh)} · ${s.el[zh ? 1 : 0]}';

/// Where a sign sits in the year's round ([signs] runs from Capricorn).
int signIndex(Sign s) => math.max(0, signs.indexWhere((x) => x.k == s.k));

/// The sign [n] places after [s] in the year (negative goes back); the round has no end.
Sign signAfter(Sign s, int n) => signs[((signIndex(s) + n) % 12 + 12) % 12];

/// "Dec 22" / "12月22日": the day a sign starts, and the day it ends.
String signStart(Sign s, bool zh) => zh ? '${s.from[0]}月${s.from[1]}日' : '${_mon[s.from[0] - 1]} ${s.from[1]}';
String signEnd(Sign s, bool zh) => zh ? '${s.to[0]}月${s.to[1]}日' : '${_mon[s.to[0] - 1]} ${s.to[1]}';

/// The one line under the year's skies (0.133.0): for today's sign when it ends and what follows, "Until Dec 21 · then
/// Capricorn"; for any other, the day it starts, "From Dec 22".
String signWhen(Sign s, Sign now, bool zh) => s.k == now.k
    ? (zh ? '到 ${signEnd(s, zh)} · 然后是${signAfter(s, 1).zh}' : 'Until ${signEnd(s, zh)} · then ${signAfter(s, 1).en}')
    : (zh ? '${signStart(s, zh)}开始' : 'From ${signStart(s, zh)}');

/// Ten slots per sign on the 358 x 400 panel, slot centres in panel points.
const _layouts = <String, List<List<int>>>{
  'scorpio': [[72, 56], [130, 92], [116, 160], [172, 214], [150, 282], [196, 338], [262, 350], [306, 308], [300, 244], [252, 206]],
  'sagittarius': [[61, 195], [111, 152], [159, 103], [224, 90], [262, 156], [298, 237], [233, 294], [159, 310], [132, 248], [185, 186]],
  'capricorn': [[304, 138], [249, 173], [191, 201], [137, 238], [110, 172], [54, 204], [90, 280], [185, 283], [251, 290], [304, 251]],
  'aquarius': [[80, 136], [140, 162], [203, 182], [229, 114], [285, 159], [256, 234], [200, 263], [153, 299], [94, 296], [54, 256]],
  'pisces': [[145, 120], [142, 186], [86, 219], [71, 285], [134, 285], [192, 264], [247, 243], [304, 251], [304, 185], [248, 156]],
  'aries': [[304, 142], [249, 174], [190, 150], [136, 186], [75, 169], [54, 235], [116, 248], [180, 242], [245, 237], [301, 270]],
  'taurus': [[66, 108], [123, 141], [178, 174], [232, 136], [292, 161], [304, 227], [286, 288], [224, 302], [195, 243], [158, 300]],
  'gemini': [[88, 117], [145, 160], [167, 226], [226, 255], [273, 322], [292, 255], [298, 190], [254, 138], [213, 88], [149, 94]],
  'cancer': [[133, 65], [168, 134], [164, 200], [219, 236], [165, 274], [107, 296], [207, 332], [266, 284], [278, 208], [244, 152]],
  'leo': [[230, 80], [227, 148], [230, 214], [167, 228], [113, 263], [58, 228], [273, 268], [230, 317], [167, 298], [59, 299]],
  'virgo': [[266, 119], [206, 146], [190, 213], [127, 199], [117, 265], [54, 258], [292, 189], [287, 253], [226, 272], [170, 299]],
  'libra': [[77, 153], [132, 117], [198, 110], [256, 140], [265, 208], [230, 274], [165, 279], [112, 241], [140, 182], [205, 181]],
};

final _ring = [for (var i = 0; i < 10; i++) [(179 + 128 * math.cos(-math.pi / 2 + i * math.pi * 2 / 10)).round(), (196 + 128 * math.sin(-math.pi / 2 + i * math.pi * 2 / 10)).round()]];

/// The layout for a sign; [up] lifts the pattern for the shorter panel of a group that is just you.
({List<List<int>> slots, String art, bool fig}) signLayout(Sign s, [int up = 0]) {
  final l = _layouts[s.k];
  return (slots: [for (final p in l ?? _ring) [p[0], p[1] - up]], art: l == null ? '' : 'assets/sky/${s.k}.webp', fig: l != null);
}
