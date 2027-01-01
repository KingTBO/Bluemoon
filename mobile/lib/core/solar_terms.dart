// The 24 solar terms (二十四节气) for the China edition's Friends sky (Tengbo, 6 Dec 2026: "朋友这个功能 在国外…设计星座 但是在国内
// 可以是中国的24节气", look A+C picked the same day). A term starts each time the sun has moved another 15° along its path
// (立春 at 315°), worked out here from the sun's apparent longitude (Meeus, Astronomical Algorithms ch. 25, low accuracy: within
// about 0.01°, a quarter of an hour) by Beijing time. Each term has its three pentads (七十二候, one every 5°) with a plain
// gloss (old lines that are ancient beliefs say 古人以为…), and the lunar mansion (宿) the sun passes through in that term,
// worked out from the mansions' determinative stars (Stellarium's Chinese sky culture): no two terms share one. The ten
// places on the 358 x 400 panel are drawn from the mansion's real pattern, opened up so six friends and their names fit
// beside the term's name on the right; [SolarTerm.edges] are the mansion's lines between those places.
import 'dart:math' as math;
import 'now.dart';

class SolarTerm {
  final String k, zh, xiu;
  final List<String> hou, gloss;
  final List<List<int>> slots, edges;
  const SolarTerm(this.k, this.zh, this.xiu, this.hou, this.gloss, this.slots, this.edges);

  /// 春 夏 秋 冬: 立春 to 谷雨, 立夏 to 大暑 ...
  String get season => '春夏秋冬'[termIndex(this) ~/ 6];
}

/// From 立春 (the sun at 315°) round the year to 大寒.
const solarTerms = [
  SolarTerm('lichun', '立春', '女', ['东风解冻', '蛰虫始振', '鱼陟负冰'], ['春风吹来 冰开始化了', '冬眠的虫子开始动了', '鱼儿游上来贴着薄冰'], [[61, 88], [146, 70], [155, 159], [71, 165], [176, 226], [230, 308], [52, 232], [64, 298], [230, 100], [147, 293]], [[0, 1], [0, 3], [1, 2], [2, 3], [4, 5]]),
  SolarTerm('yushui', '雨水', '危', ['獭祭鱼', '鸿雁来', '草木萌动'], ['水獭把鱼摆在岸边', '大雁从南方飞回来', '草木开始发芽'], [[61, 86], [147, 120], [74, 196], [160, 217], [230, 186], [230, 252], [52, 270], [129, 294], [230, 96], [212, 318]], [[0, 1], [1, 2], [3, 4], [3, 5], [4, 5]]),
  SolarTerm('jingzhe', '惊蛰', '室', ['桃始华', '仓庚鸣', '鹰化为鸠'], ['桃花开了', '黄鹂开始唱歌', '古人以为鹰变成了布谷鸟'], [[77, 69], [85, 205], [165, 81], [228, 111], [169, 192], [230, 217], [52, 295], [135, 298], [217, 300], [107, 139]], [[0, 1], [2, 3], [4, 5]]),
  SolarTerm('chunfen', '春分', '壁', ['玄鸟至', '雷乃发声', '始电'], ['燕子飞回来了', '开始打雷了', '开始有闪电了'], [[54, 64], [70, 210], [109, 136], [148, 68], [221, 140], [203, 220], [52, 294], [135, 298], [218, 301], [230, 52]], [[0, 1], [2, 3], [3, 4], [4, 5]]),
  SolarTerm('qingming', '清明', '奎', ['桐始华', '田鼠化为鴽', '虹始见'], ['泡桐花开了', '古人以为田鼠变成了鹌鹑', '雨后开始见到彩虹'], [[70, 87], [153, 65], [214, 104], [230, 171], [172, 232], [85, 222], [146, 164], [52, 297], [135, 298], [230, 307]], [[0, 1], [0, 5], [1, 2], [2, 3], [3, 4], [4, 5]]),
  SolarTerm('guyu', '谷雨', '娄', ['萍始生', '鸣鸠拂其羽', '戴胜降于桑'], ['水面长出浮萍', '布谷鸟梳理羽毛', '戴胜鸟落在桑树上'], [[61, 140], [122, 110], [183, 136], [134, 214], [193, 243], [230, 311], [56, 239], [114, 298], [218, 70], [52, 60]], [[0, 1], [1, 2], [3, 4], [4, 5]]),
  SolarTerm('lixia', '立夏', '胃', ['蝼蝈鸣', '蚯蚓出', '王瓜生'], ['田里的蝼蛄叫起来了', '蚯蚓钻出地面', '王瓜的藤蔓长起来'], [[82, 91], [166, 75], [128, 160], [52, 221], [135, 231], [217, 231], [218, 150], [52, 298], [148, 298], [230, 312]], [[0, 1], [0, 2], [1, 2], [3, 4], [4, 5]]),
  SolarTerm('xiaoman', '小满', '昴', ['苦菜秀', '靡草死', '麦秋至'], ['苦菜长得正旺', '细软的草被晒枯了', '麦子快成熟了'], [[71, 89], [135, 113], [193, 78], [230, 150], [195, 225], [132, 198], [73, 251], [132, 298], [230, 291], [52, 170]], [[0, 1], [1, 2], [1, 5], [2, 3], [3, 4], [4, 5]]),
  SolarTerm('mangzhong', '芒种', '毕', ['螳螂生', '鵙始鸣', '反舌无声'], ['小螳螂出生了', '伯劳鸟开始叫', '反舌鸟不再鸣叫'], [[52, 80], [98, 150], [144, 220], [190, 150], [230, 80], [140, 297], [65, 260], [230, 230], [224, 307], [138, 60]], [[0, 1], [1, 2], [2, 3], [2, 5], [3, 4]]),
  SolarTerm('xiazhi', '夏至', '参', ['鹿角解', '蜩始鸣', '半夏生'], ['鹿角开始脱落', '知了开始叫了', '半夏草长出来'], [[67, 66], [217, 73], [222, 300], [73, 290], [135, 184], [193, 157], [134, 91], [147, 253], [52, 199], [230, 225]], [[0, 4], [1, 5], [2, 5], [3, 4], [4, 5]]),
  SolarTerm('xiaoshu', '小暑', '井', ['温风至', '蟋蟀居壁', '鹰始挚'], ['吹来的风变热了', '蟋蟀躲到墙边避暑', '小鹰开始学捕猎'], [[74, 76], [85, 164], [101, 231], [163, 66], [172, 161], [197, 236], [230, 93], [52, 298], [137, 298], [230, 312]], [[0, 1], [1, 2], [3, 4], [4, 5]]),
  SolarTerm('dashu', '大暑', '鬼', ['腐草为萤', '土润溽暑', '大雨时行'], ['古人以为腐草化成萤火虫', '土地潮湿 天气闷热', '常常下大雨'], [[56, 67], [183, 74], [174, 165], [74, 207], [148, 231], [230, 318], [113, 134], [52, 296], [134, 298], [230, 242]], [[0, 1], [0, 3], [1, 2], [2, 3], [4, 5]]),
  SolarTerm('liqiu', '立秋', '柳', ['凉风至', '白露降', '寒蝉鸣'], ['风开始凉了', '早晨有了露水', '寒蝉开始叫'], [[52, 210], [66, 123], [126, 70], [187, 96], [218, 170], [191, 245], [113, 269], [55, 298], [230, 313], [135, 170]], [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5]]),
  SolarTerm('chushu', '处暑', '星', ['鹰乃祭鸟', '天地始肃', '禾乃登'], ['鹰开始大量捕鸟', '万物开始萧瑟', '稻谷成熟了'], [[52, 87], [135, 168], [147, 100], [218, 168], [164, 235], [220, 303], [52, 231], [105, 298], [230, 79], [52, 164]], [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5]]),
  SolarTerm('bailu', '白露', '张', ['鸿雁来', '玄鸟归', '群鸟养羞'], ['大雁往南飞来', '燕子飞回南方', '鸟儿储存过冬的食物'], [[53, 165], [101, 99], [177, 74], [221, 141], [200, 232], [110, 232], [141, 165], [52, 298], [148, 298], [230, 303]], [[0, 1], [0, 5], [1, 2], [2, 3], [3, 4], [4, 5]]),
  SolarTerm('qiufen', '秋分', '翼', ['雷始收声', '蛰虫坯户', '水始涸'], ['雷声渐渐停了', '虫子封好洞口准备冬眠', '河水开始变浅'], [[52, 129], [110, 65], [158, 134], [218, 86], [199, 201], [135, 231], [52, 231], [88, 298], [171, 306], [230, 269]], [[0, 1], [1, 2], [2, 3], [2, 5], [3, 4], [4, 5]]),
  SolarTerm('hanlu', '寒露', '轸', ['鸿雁来宾', '雀入大水为蛤', '菊有黄华'], ['最后一批大雁也到了', '古人以为雀变成了蛤蜊', '菊花开了'], [[92, 78], [201, 77], [218, 207], [110, 212], [150, 144], [171, 274], [52, 270], [111, 298], [230, 310], [52, 145]], [[0, 1], [0, 3], [1, 2], [2, 3], [2, 5]]),
  SolarTerm('shuangjiang', '霜降', '亢', ['豺乃祭兽', '草木黄落', '蛰虫咸俯'], ['豺开始捕猎备冬', '草木变黄落叶', '虫子都躲起来冬眠'], [[55, 104], [115, 63], [193, 88], [227, 155], [83, 229], [169, 232], [52, 298], [230, 263], [141, 298], [138, 160]], [[0, 1], [1, 2], [2, 3], [4, 5]]),
  SolarTerm('lidong', '立冬', '氐', ['水始冰', '地始冻', '雉入大水为蜃'], ['水开始结冰', '土地开始冻上', '古人以为野鸡变成了大蛤'], [[89, 87], [203, 70], [230, 174], [104, 220], [193, 241], [230, 318], [52, 296], [154, 150], [134, 298], [52, 154]], [[0, 1], [0, 3], [1, 2], [2, 3], [4, 5]]),
  SolarTerm('xiaoxue', '小雪', '房', ['虹藏不见', '天气上升地气下降', '闭塞而成冬'], ['彩虹看不见了', '天地之气各走各的', '天地闭塞 进入寒冬'], [[73, 70], [76, 139], [92, 207], [114, 273], [160, 133], [206, 201], [230, 267], [158, 60], [172, 316], [52, 298]], [[0, 1], [1, 2], [2, 3], [4, 5]]),
  SolarTerm('daxue', '大雪', '尾', ['鹖鴠不鸣', '虎始交', '荔挺出'], ['寒号鸟也不叫了', '老虎开始求偶', '马蔺草冒出新芽'], [[76, 70], [65, 144], [111, 227], [148, 295], [221, 229], [230, 160], [167, 93], [52, 271], [230, 318], [147, 160]], [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5]]),
  SolarTerm('dongzhi', '冬至', '箕', ['蚯蚓结', '麋角解', '水泉动'], ['蚯蚓蜷在土里', '麋鹿的角脱落了', '地下泉水开始流动'], [[55, 111], [147, 82], [173, 184], [74, 217], [193, 250], [230, 318], [52, 298], [135, 298], [220, 111], [115, 150]], [[0, 1], [0, 3], [1, 2], [2, 3], [4, 5]]),
  SolarTerm('xiaohan', '小寒', '斗', ['雁北乡', '鹊始巢', '雉始雊'], ['大雁开始往北飞', '喜鹊开始筑巢', '野鸡开始鸣叫'], [[65, 66], [130, 113], [193, 177], [230, 110], [230, 254], [172, 318], [52, 165], [134, 241], [75, 298], [52, 231]], [[0, 1], [1, 2], [2, 3], [2, 5], [3, 4], [4, 5], [6, 7], [6, 9], [7, 8], [8, 9]]),
  SolarTerm('dahan', '大寒', '牛', ['鸡始乳', '征鸟厉疾', '水泽腹坚'], ['母鸡开始孵小鸡', '鹰隼飞得又快又猛', '湖面冻得最厚'], [[52, 83], [128, 59], [187, 118], [88, 170], [150, 196], [212, 236], [52, 274], [132, 298], [216, 318], [230, 50]], [[0, 1], [0, 3], [1, 2], [3, 4], [4, 5]]),
];

int termIndex(SolarTerm t) => math.max(0, solarTerms.indexWhere((x) => x.k == t.k));

const _d2r = math.pi / 180;

/// The sun's apparent ecliptic longitude in degrees (0..360) at a moment.
double sunLongitude(DateTime t) {
  final jd = t.toUtc().millisecondsSinceEpoch / 86400000 + 2440587.5, c = (jd - 2451545.0) / 36525;
  final l0 = 280.46646 + 36000.76983 * c + 0.0003032 * c * c;
  final m = (357.52911 + 35999.05029 * c - 0.0001537 * c * c) * _d2r;
  final eq = (1.914602 - 0.004817 * c - 0.000014 * c * c) * math.sin(m) + (0.019993 - 0.000101 * c) * math.sin(2 * m) + 0.000289 * math.sin(3 * m);
  final om = (125.04 - 1934.136 * c) * _d2r;
  return ((l0 + eq - 0.00569 - 0.00478 * math.sin(om)) % 360 + 360) % 360;
}

/// Degrees since 立春 (0..360).
double _sinceSpring(DateTime t) => ((sunLongitude(t) - 315) % 360 + 360) % 360;

/// The moment the sun reaches the start of term [i] (0 = 立春), the one nearest [near].
DateTime termMoment(int i, DateTime near) {
  final want = (315 + 15 * i) % 360;
  var t = near.toUtc();
  for (var n = 0; n < 6; n++) {
    final off = ((want - sunLongitude(t) + 540) % 360) - 180; // -180..180
    t = t.add(Duration(milliseconds: (off / 360 * 365.2422 * 86400000).round()));
    if (off.abs() < 1e-6) break;
  }
  return t;
}

/// The day in Beijing (y, m, d) of a moment.
DateTime _bjDay(DateTime t) {
  final b = t.toUtc().add(const Duration(hours: 8));
  return DateTime.utc(b.year, b.month, b.day);
}

/// The sky on one day: the term in force at that day's end in Beijing (so the day a term begins is already that term's,
/// as calendars count it), which of its three pentads, and its first and last day.
class TermDay {
  final SolarTerm term;
  final int hou; // 0 初候, 1 二候, 2 三候
  final DateTime from, to; // days in Beijing (UTC midnight of that date)
  const TermDay(this.term, this.hou, this.from, this.to);
  int get i => termIndex(term);
  SolarTerm get next => solarTerms[(i + 1) % 24];
}

/// "2026-12-06" (or today on this phone) -> that day's term. Without a day it takes the phone's own date, the day
/// Friends shows, so the sky's ink and the term on the page agree (they did not between midnight in Beijing and
/// midnight where the phone is).
TermDay termOfDay([String? day]) {
  final m = day == null ? null : RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(day);
  final DateTime d;
  if (m == null) {
    final n = Now.dt();
    d = DateTime.utc(n.year, n.month, n.day);
  } else {
    d = DateTime.utc(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  }
  final end = d.add(const Duration(hours: 15, minutes: 59, seconds: 59)); // 23:59:59 in Beijing
  final s = _sinceSpring(end), i = (s ~/ 15) % 24, hou = math.min(2, (s % 15) ~/ 5);
  final from = _bjDay(termMoment(i, end));
  final next = _bjDay(termMoment((i + 1) % 24, from.add(const Duration(days: 15))));
  return TermDay(solarTerms[i], hou, from, next.subtract(const Duration(days: 1)));
}

/// The term [n] places after [t] (negative goes back); the round has no end.
SolarTerm termAfter(SolarTerm t, int n) => solarTerms[((termIndex(t) + n) % 24 + 24) % 24];

const _num = ['〇', '一', '二', '三', '四', '五', '六', '七', '八', '九', '十', '十一', '十二'];

/// 7 -> 七, 18 -> 十八, 21 -> 廿一, 30 -> 三十
String cnDayNum(int d) => d <= 10 ? _num[d] : d < 20 ? '十${_num[d - 10]}' : d == 20 ? '二十' : d < 30 ? '廿${_num[d - 20]}' : d == 30 ? '三十' : '三十一';
String cnMonth(int m) => '${_num[m]}月';

/// "十二月七日 至 廿一日", or "六月廿一日 至 七月六日" across a month.
String termDates(TermDay d) =>
    '${cnMonth(d.from.month)}${cnDayNum(d.from.day)}日 至 ${d.to.month == d.from.month ? '' : cnMonth(d.to.month)}${cnDayNum(d.to.day)}日';

/// "12月7日 – 12月21日" for a term in a given year round [near].
(DateTime, DateTime) termSpan(SolarTerm t, DateTime near) {
  final i = termIndex(t), from = _bjDay(termMoment(i, near)), next = _bjDay(termMoment((i + 1) % 24, from.add(const Duration(days: 15))));
  return (from, next.subtract(const Duration(days: 1)));
}

const houNames = ['初候', '二候', '三候'];

/// A term's ten places, lifted by [up] for the shorter panel of a group that is just you.
List<List<int>> termSlots(SolarTerm t, [int up = 0]) => [for (final p in t.slots) [p[0], p[1] - up]];

/// The traditional colour of each season on the paper: 青 for spring, 朱 for summer, 赭 for autumn, 墨 for winter.
const seasonInk = {'春': 0xFF3E7D6B, '夏': 0xFFB7312C, '秋': 0xFFA0652E, '冬': 0xFF2E2D2A};
