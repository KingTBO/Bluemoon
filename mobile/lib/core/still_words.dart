// What 轻伴's pull-down moon page says where its clock stood (Tengbo, 2026-12-22: "与其 把时间放在上面 其实也没什么用 倒不如
// 我们可以放一些就是关于断食鼓励的话语"; 2026-12-23: "可以把时钟去掉 然后换一些 比较激励人的话语 … 按场景投放比随机投放效果好得多 … 文案
// 要短 … 最好控制在 20 字以内，最多不超过两行 … 给一个可以每天换的机制"). One sentence at a time, by where the fast is, a
// different one the next day. The sentences are fixed here: written by people (drafted with 豆包, picked and trimmed by
// Tengbo and us, read by Chen), never made on the phone and never fetched. Since 0.316.1 eleven of them are plain words
// (Tengbo, 2026-12-26: "有些话 他想说了 但又没说完 … 你不是在忍 你是在选 这都什么跟什么呀 说了像没说 … 干脆 用一些比较直白的话 比如说 早点
// 歇息 别太累着了"): say the thing itself, as a friend would, and no figure of speech that has to be worked out.
//
// Rules for every sentence:
// - 20 characters at most, not counting the marks, and two lines at most (test/qingban_moon_words_test.dart).
// - never 坚持, 再忍, 撑, 别放弃 or 加油: nothing that asks her to hold on, and nothing after the goal that asks her to go on.
// - no calories, weight, numbers or promises about the body. Three of Tengbo's own picks speak of hunger and fat (7, 10
//   and 14 of 豆包's sheet); they stand only from 13 hours, on a plan that goes that far, never in Care mode.
// - an early end is met kindly; nothing here blames, counts or compares.
// - Care mode gets only the sentences of [StillScene.rest], [StillScene.done] and [StillScene.eat]; so does a fast of
//   24 hours or more while it runs: nothing here cheers a long fast on (CLAUDE.md, "Long fasts stay gated").
// A new sentence must also be in 轻伴's Song font: run tool/cn_fonts.sh (test/qingban_song_test.dart checks it).

/// Where she is, as far as the app can know it.
enum StillScene {
  /// The fast's first two hours.
  begin,

  /// From two hours to half of her own goal.
  early,

  /// Past half of her own goal.
  half,

  /// From 13 hours until the goal, on a plan that goes that far.
  late,

  /// From 22:00 to 05:00 while a fast runs, after its first two hours.
  night,

  /// The goal is reached and the fast still runs.
  done,

  /// The eating window after a fast that reached its goal.
  eat,

  /// The eating window after a fast that was ended before its goal.
  eased,

  /// No fast and no eating window; and every running fast in Care mode or with a goal of 24 hours or more.
  rest,
}

const stillWords = <StillScene, List<String>>{
  StillScene.begin: ['刚开始，不用想太远，先过眼前这一会儿。', '不用想全天，先过下一个小时。'],
  StillScene.early: ['饿是一阵一阵的，过一会儿就好了。', '饿待一会儿就走，你比它有耐心。', '饿了就喝口温水，慢慢来。', '想吃的东西明天还在，不着急。', '想吃，不等于要吃。先喝口水，再等十分钟。'],
  StillScene.half: ['断食过半，你已经翻过了最难的那座山。'],
  StillScene.late: ['现在的饿，不是缺，是在腾地方。', '此刻的饿，是脂肪在敲门，问能不能进来。', '你现在的样子，就是当初想要的样子。', '这会儿想吃很正常，喝点水，走一走。', '累了就歇一会儿，不一定是饿了。'],
  StillScene.night: ['不早了，早点歇息，别太累着。', '夜深了，放下手机，好好睡一觉。'],
  StillScene.done: ['今天的目标达成了，辛苦了。'],
  StillScene.eat: ['可以吃饭了，慢慢吃，好好享受。', '第一口慢一点，身体等了很久，别吓到它。', '断食结束的那一刻，你已经比昨天更强了。'],
  StillScene.eased: ['吃了一顿不会毁掉什么，自责才会。', '不用等明天，下一顿就可以重新开始。', '你不需要完美。'],
  StillScene.rest: ['不是跟食物较劲，是学会和自己相处。', '每一次断食，都是对自己说一次「我可以」。', '慢慢来，身体比你想象的有耐心。'],
};

/// Only in [StillScene.begin], on a fast started in the morning.
const stillMorning = '早安，今天也慢慢来。';

/// Only in [StillScene.done], the first time she reaches a goal this long (Tengbo, 2026-12-23, of 豆包's 26; picked over
/// "her longest fast ever", which would praise going longer).
const stillFirst = '今天你已经做到了昨天觉得做不到的事。';

/// The hunger and fat sentences begin here.
const stillLateH = 13.0;

/// From this goal on a running fast gets only [StillScene.rest]: the 24 h and 36 h fasts and a long custom goal.
const stillLongH = 24.0;

/// The scene of this moment. [el] and [goal] are hours, [hour] the hour of the day; [eating] is the eating window, and
/// [lastDone] whether the fast before it reached its goal.
StillScene stillScene({required bool fasting, double el = 0, double goal = 16, int hour = 12, bool eating = false, bool lastDone = true, bool care = false}) {
  if (fasting) {
    if (el >= goal) return StillScene.done;
    if (care || goal >= stillLongH) return StillScene.rest;
    if (el < 2) return StillScene.begin;
    if (hour >= 22 || hour < 5) return StillScene.night;
    if (el >= stillLateH) return StillScene.late;
    return el >= goal / 2 ? StillScene.half : StillScene.early;
  }
  if (eating) return lastDone || care ? StillScene.eat : StillScene.eased;
  return StillScene.rest;
}

/// The sentence of [scene] on the day numbered [day] (any count of days that goes up by one a day; the caller takes the
/// day the fast began, so a fast keeps its sentence over midnight): the scene's sentences in turn, one a day.
/// [morning]: the fast began between 05:00 and 11:00. [first]: no earlier fast reached a goal this long (the caller
/// leaves it false for a goal of [stillLongH] or more).
String stillSay(StillScene scene, int day, {bool morning = false, bool first = false}) {
  if (scene == StillScene.done && first) return stillFirst;
  final l = [if (scene == StillScene.begin && morning) stillMorning, ...stillWords[scene]!];
  return l[(day % l.length + l.length) % l.length];
}

/// Where a long sentence with no mark inside is broken: after this many characters.
const stillBreaks = {stillFirst: 8};

/// [s] in two lines when it is longer than one line holds: broken after the comma or full stop nearest its middle, or
/// where [stillBreaks] says.
String stillLines(String s) {
  if (s.length <= 13) return s;
  var best = (stillBreaks[s] ?? 0) - 1;
  for (var i = 0; i < s.length - 1; i++) {
    if ((s[i] == '，' || s[i] == '。') && (best < 0 || (i + 1 - s.length / 2).abs() < (best + 1 - s.length / 2).abs())) best = i;
  }
  return best < 0 ? s : '${s.substring(0, best + 1)}\n${s.substring(best + 1)}';
}

/// Every sentence the page can say, for the font tool and the tests.
List<String> get stillAll => [for (final l in stillWords.values) ...l, stillMorning, stillFirst];
