// Writes lib/ui/ph.dart: 轻伴's icons, copied path by path from Phosphor Icons (https://phosphoricons.com, MIT;
// Tengbo picked "甲 Phosphor" from four sets, 2026-12-21). One Dart constant per icon, holding the regular and the bold
// drawing and, where the app fills an icon (the chosen tab, the place arrow), the filled one. LineIcon draws them.
//
//   npm i --no-save @phosphor-icons/core@2.1.1      (anywhere)
//   node tool/ph_icons.mjs <path to node_modules/@phosphor-icons/core>     (from mobile/)
//
// To add an icon: add a line to ICONS (Dart name, Phosphor name, 'f' to carry the filled drawing too), run this again,
// and run tool/ph_tab_icons.mjs if a tab's icon changed. The two drawings at the foot (the bathroom scale and the
// Dynamic Island) are ours: Phosphor has neither, so they are drawn on its grid (256 box, 16 line, 24 in bold).
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const pkg = process.argv[2];
if (!pkg) throw new Error('usage: node tool/ph_icons.mjs <path to node_modules/@phosphor-icons/core>');
const version = JSON.parse(readFileSync(join(pkg, 'package.json'), 'utf8')).version;

// [Dart name, Phosphor name, 'f' = also the filled drawing, what it stands for in 轻伴]
const ICONS = [
  // the tab bar
  ['moon', 'moon', 'f', '今天, by night'],
  ['sun', 'sun', 'f', '今天, by day'],
  ['calendar', 'calendar-blank', 'f', '日子'],
  ['users', 'users', 'f', '朋友'],
  ['userCircle', 'user-circle', 'f', '我的'],
  // setup
  ['bed', 'bed', '', '把作息调回来'],
  ['cookie', 'cookie', '', '戒掉夜宵和零食'],
  ['plant', 'plant', '', '养个好习惯'],
  ['smiley', 'smiley', '', '每天感觉更好'],
  ['footprints', 'footprints', '', '这是第一次'],
  ['sealCheck', 'seal-check', '', '以前断过'],
  ['handWaving', 'hand-waving', '', '先不用 (the takeout question)'],
  ['navArrow', 'navigation-arrow', 'f', '当前位置'],
  // Me
  ['calendarStar', 'calendar-star', '', '弹性日'],
  ['moped', 'moped', '', '断食时挡外卖'],
  ['clock', 'clock', '', '通常开始时间'],
  ['palette', 'palette', '', '外观'],
  ['vibrate', 'vibrate', '', '振动'],
  ['speaker', 'speaker-high', '', '声音'],
  ['bell', 'bell', '', '通知'],
  ['sphere', 'sphere', '', '3D 月亮和太阳'],
  ['heartbeat', 'heartbeat', '', '健康 App'],
  ['armchair', 'armchair', '', '休息一下'],
  ['clipboard', 'clipboard-text', '', '健康回答'],
  ['mapPin', 'map-pin', '', '位置'],
  ['person', 'person', '', '关于你'],
  ['export', 'export', '', '导出我的记录'],
  ['trash', 'trash', '', '清除所有数据'],
  ['userMinus', 'user-minus', '', '删除账号'],
  ['chat', 'chat-circle-text', '', '意见反馈'],
  ['lock', 'lock', 'f', '隐私政策; a picture that is not open yet'],
  ['fileText', 'file-text', '', '使用条款'],
  ['airplane', 'airplane-tilt', 'f', '旅行中'],
  ['heart', 'heart', 'f', '休养中'],
  // Friends
  ['userPlus', 'user-plus', '', '邀请朋友'],
  ['plus', 'plus', '', '新建小组'],
  ['key', 'key', '', '用邀请码加入'],
  ['pencil', 'pencil-simple', '', '重命名小组; change a time'],
  ['user', 'user', '', '我的名字; no picture yet'],
  ['flag', 'flag', '', '举报成员'],
  ['signOut', 'sign-out', '', '退出小组, 移出小组'],
  ['copy', 'copy', '', '复制'],
  ['dots', 'dots-three', '', '更多'],
  ['download', 'download-simple', '', '保存二维码'],
  ['images', 'images', '', '从相册选择'],
  ['camera', 'camera', '', '换头像'],
  // Today and the body
  ['info', 'info', '', '说明'],
  ['bowl', 'bowl-steam', '', '重新开始吃'],
  ['fire', 'fire', '', '燃脂'],
  ['lightning', 'lightning', '', '新燃料'],
  ['hourglass', 'hourglass', '', '长时间断食'],
  ['forkKnife', 'fork-knife', '', '消化; 停止进食时间'],
  ['waves', 'waves', '', '平稳'],
  ['hexagon', 'hexagon', '', '用糖'],
  // Days before the first fast (0.325.0)
  ['star', 'star', '', '按住星空: the sky over Today can be held'],
  ['squaresFour', 'squares-four', '', '把月亮放到桌面: the Home Screen widget'],
  ['path', 'path', '', '断食时身体会经过什么: the stages of a fast, before one'],
  ['cloudUp', 'cloud-arrow-up', '', '登录，备份你的断食: sign in to back up'],
];

// ours, as steps: `~w path` strokes a path w wide, `c cx cy r` fills a circle, anything else fills a path
const scale = w => `~${w} M68 40H188A28 28 0 0 1 216 68V188A28 28 0 0 1 188 216H68A28 28 0 0 1 40 188V68A28 28 0 0 1 68 40Z|~${w} M84 120a44 44 0 0 1 88 0Z|~${w} M128 120l18-24`;
const island = (w, dot) => `~${w} M68 88H188A40 40 0 0 1 188 168H68A40 40 0 0 1 68 88Z|c 180 128 ${dot}`;
const OWN = [
  ['scale', [scale(16), scale(24)], '年后减重: a bathroom scale (Phosphor has only the scales of justice)'],
  ['island', [island(16, 12), island(24, 14)], '灵动岛: the pill at the top of an iPhone, with its camera'],
];

function d(name, weight) {
  const file = join(pkg, 'assets', weight, name + (weight === 'regular' ? '' : '-' + weight) + '.svg');
  const svg = readFileSync(file, 'utf8');
  const paths = [...svg.matchAll(/<path d="([^"]+)"\/>/g)].map(m => m[1]);
  // one plain filled path in a 256 box is all LineIcon reads; anything else must be looked at by hand
  if (paths.length !== 1 || /<(?!svg|\/svg|path)\w/.test(svg) || !svg.includes('viewBox="0 0 256 256"')) throw new Error('not one plain path: ' + file);
  if (/[^MmLlHhVvQqCcSsAaZz0-9.,\- e]/.test(paths[0])) throw new Error('a path command svgPath does not read: ' + file);
  return paths[0];
}

let out = `// GENERATED by tool/ph_icons.mjs from @phosphor-icons/core ${version}. Do not edit by hand: change the list in the tool
// and run it again.
//
// Phosphor Icons, Copyright (c) 2023 Phosphor Icons, MIT License (assets/licenses/phosphor.txt, shown with the app's
// other licences).
import '../core/edition.dart';

/// 轻伴's icons (Tengbo, 2026-12-21: "现在的icon 还不够严谨和代表性", picked "甲 Phosphor" and then "就按这张图换"):
/// one set, one icon for one meaning. Each constant is \`@regular;bold\` or \`@regular;bold;fill\`, read by LineIcon: the
/// regular drawing at 20 points and up, the bold one below (Me's 18 point tiles), the filled one where an icon is filled.
/// Bluemoon keeps its own drawings: use [Ph.cn] where a screen is shared.
class Ph {
  /// [ph] in 轻伴, [own] in Bluemoon.
  static String cn(String ph, String own) => isChina ? ph : own;

`;
for (const [dart, name, f, means] of ICONS) {
  const parts = [d(name, 'regular'), d(name, 'bold')];
  if (f) parts.push(d(name, 'fill'));
  out += `  /// ${name}: ${means}\n  static const ${dart} = '@${parts.join(';')}';\n`;
}
out += '\n  // ours, on Phosphor\'s grid\n';
for (const [dart, parts, means] of OWN) out += `  /// ${means}\n  static const ${dart} = '@${parts.join(';')}';\n`;
out += `
  /// The tab bar's five, by the bar's own names. The chosen tab's icon is the filled drawing.
  static const tabs = {'moon': moon, 'sun': sun, 'days': calendar, 'friends': users, 'me': userCircle};

  /// The names of the template pictures in the iPhone app's asset catalog, off and on (tool/ph_tab_icons.mjs draws them
  /// from the drawings above, for Apple's own tab bar on iOS 26).
  static String tabAsset(String kind, {required bool on}) => 'Ph\${kind[0].toUpperCase()}\${kind.substring(1)}\${on ? 'On' : ''}';
}
`;
writeFileSync(join(root, 'lib/ui/ph.dart'), out);
console.log('wrote lib/ui/ph.dart:', ICONS.length, 'from Phosphor', version + ',', OWN.length, 'ours,', out.length, 'bytes');
