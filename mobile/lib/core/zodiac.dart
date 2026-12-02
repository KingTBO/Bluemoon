// The month's western star sign for a Friends group (the web app's js/zodiac.js). It follows the usual tropical dates and the
// person's own local date. Every sign has ten slots along its figure, in the order people join (you first), and an engraved
// figure (assets/sky/*.webp, from Sidney Hall's Urania's Mirror, 1825, public domain).
import 'dart:math' as math;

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
  final now = DateTime.now();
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

/// "Sag" / "射手": the short name on the year's ruler.
String signShort(Sign s, bool zh) => zh ? s.zh.substring(0, 2) : s.en.substring(0, 3);

/// What the story card says about a sign's real constellation (0.132.0): the figure, its brightest star, the month it stands
/// highest in the evening, and one thing about that part of the sky. Sky facts only, never a horoscope and nothing about
/// people. Star names are the International Astronomical Union's; the brightest star is by apparent magnitude; the month is
/// when the constellation crosses the meridian at about 9 in the evening (the same on both halves of the Earth).
class SignStory {
  final String fig, star, starZh, fact, factZh;
  final int best; // month
  const SignStory(this.fig, this.star, this.starZh, this.best, this.fact, this.factZh);
}

const _stories = <String, SignStory>{
  'capricorn': SignStory('the Sea Goat', 'Deneb Algedi', '垒壁阵四', 9, 'One of the oldest star figures: a goat with the tail of a fish.', '最古老的星座形象之一：长着鱼尾的山羊。'),
  'aquarius': SignStory('the Water Bearer', 'Sadalsuud', '虚宿一', 10, 'The Helix Nebula, one of the nearest of its kind, lies here.', '螺旋星云就在这里，是离我们最近的行星状星云之一。'),
  'pisces': SignStory('the Fishes', 'Alpherg', '右更二', 11, 'The Sun crosses the sky’s equator here at the March equinox.', '每年春分，太阳在这里越过天赤道。'),
  'aries': SignStory('the Ram', 'Hamal', '娄宿三', 12, 'Two thousand years ago the March equinox lay here.', '两千年前，春分点就在这里。'),
  'taurus': SignStory('the Bull', 'Aldebaran', '毕宿五', 1, 'The Pleiades star cluster rides on the bull’s shoulder.', '昴星团就在牛的肩上。'),
  'gemini': SignStory('the Twins', 'Pollux', '北河三', 2, 'Its twin, Castor, is really six stars bound together.', '它的孪生兄弟北河二，其实是六颗星聚在一起。'),
  'cancer': SignStory('the Crab', 'Tarf', '柳宿增十', 3, 'The faintest of the twelve. The Beehive star cluster sits at its heart.', '十二星座里最暗的一个，中心是蜂巢星团。'),
  'leo': SignStory('the Lion', 'Regulus', '轩辕十四', 4, 'Its head and mane form a backwards question mark, the Sickle.', '狮子的头和鬃毛像一个反写的问号，叫作“镰刀”。'),
  'virgo': SignStory('the Maiden', 'Spica', '角宿一', 5, 'The largest of the twelve, with more than a thousand galaxies behind it.', '十二星座里最大的一个，背后有一千多个星系。'),
  'libra': SignStory('the Scales', 'Zubeneschamali', '氐宿四', 6, 'The only one of the twelve that is an object. Its stars were once the Scorpion’s claws.', '十二星座里唯一不是生灵的。它的星曾被看作天蝎的螯。'),
  'scorpio': SignStory('the Scorpion', 'Antares', '心宿二', 7, 'A red giant so large that, in the Sun’s place, it would reach past Mars.', '一颗红超巨星，放在太阳的位置，会一直延伸到火星之外。'),
  'sagittarius': SignStory('the Archer', 'Kaus Australis', '箕宿三', 8, 'The centre of our galaxy lies behind this part of the sky.', '银河系的中心就在这片天空的后面。'),
};
const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

/// The story card's three lines: "Sagittarius, the Archer", "Nov 22 – Dec 21 · Now", and the facts.
({String title, String when, String text}) signStory(Sign s, bool zh, {bool now = false}) {
  final x = _stories[s.k]!;
  return (
    title: zh ? s.zh : '${s.en}, ${x.fig}',
    when: '${signRange(s, zh)}${now ? (zh ? ' · 现在' : ' · Now') : ''}',
    text: zh ? '最亮的星：${x.starZh}。${x.best} 月的傍晚最容易看到。${x.factZh}' : 'Brightest star: ${x.star}. Best seen on ${_months[x.best - 1]} evenings. ${x.fact}',
  );
}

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
