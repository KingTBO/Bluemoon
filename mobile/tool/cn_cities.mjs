// Writes lib/core/cn_cities.g.dart: the cities and counties of mainland China, so the app can name where someone is.
//
// Why (0.300.1; Tengbo, 2026-12-22: "她在商丘，她的地点没有写是商丘，她地点写的是当前位置"): a shared location is named
// by the nearest listed city, on the phone, with nothing looked up online (lib/core/search.dart, nearCity). The list
// came from the web app (lib/core/places.g.dart, written by tool/gen_places.js and checked by CI against js/core.js,
// which is frozen) and held about 35 Chinese cities, the nearest to 商丘 being 郑州, 189 km away. This file is the
// native app's own addition; places.g.dart is not touched.
//
// What is in it: the 4 municipalities and every prefecture-level city (major: they name what is within 50 km), and the
// county-level cities, counties, banners and outlying districts (a district only when it lies more than 30 km from
// its city, such as 万州 in 重庆) that could be placed with confidence. A place that could not be placed is left out
// rather than guessed. Since not every county is in it, a minor place names only what is within 20 km of it (nearTown
// in lib/core/search.dart): someone in a county that is missing is named by the city within 50 km or "当前位置", as before.
//
// Sources, each checked against the copy this was made from:
//   names     Administrative-divisions-of-China by modood (https://github.com/modood/Administrative-divisions-of-China,
//             WTFPL), the official names: dist/provinces.json, dist/cities.json, dist/areas.json
//   places    GeoNames (https://www.geonames.org, CC BY 4.0, credited in assets/licenses/geonames.txt): every place of
//             500 people or more with its names in other languages, as packed in the Python package geonamescache
//             3.0.2 (MIT), geonamescache/data/cities500.json. A place is found by its Chinese name and its province.
//   pinyin    the npm package pinyin-pro 3.29.5 (MIT) for the English names, used here only; nothing of it is in the app
//
//   mkdir src && cd src && npm i pinyin-pro@3.29.5
//   curl -O https://raw.githubusercontent.com/modood/Administrative-divisions-of-China/master/dist/{provinces,cities,areas}.json
//   pip download geonamescache==3.0.2 --no-deps && unzip -j geonamescache-3.0.2-py3-none-any.whl geonamescache/data/cities500.json
//   node tool/cn_cities.mjs <src>                                    (from mobile/; REPORT=1 lists what was left out)
import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const src = process.argv[2];
if (!src) throw new Error('usage: node tool/cn_cities.mjs <folder with the sources>');
const SHA = {
  'provinces.json': 'a7e6a230102fee054daa7f63d91ca8da4320c11a2ddd4e5f093999b579fd7d4f',
  'cities.json': '3f569aaa0bfbeba72f1597657511c64f54107baae71710fef7146f390a41af32',
  'areas.json': 'fbe1575eecba4ffd4d50c3d2d6887bd873ceca6a203fb2d66698b5007826b6b6',
  'cities500.json': '1523be8c6f083eeee946e1c27a0916474d0f0de4361a15104fcc70218bc4d55e',
};
const read = (name) => {
  const raw = readFileSync(join(src, name));
  const sha = createHash('sha256').update(raw).digest('hex');
  if (sha !== SHA[name]) throw new Error(`${name} is not the copy this was made from (sha256 ${sha}); look at what changed, then update its SHA`);
  return JSON.parse(raw.toString('utf8'));
};
const need = createRequire(join(src, 'package.json'));
if (need('pinyin-pro/package.json').version !== '3.29.5') throw new Error('pinyin-pro is not 3.29.5, the version this was made with');
const { pinyin, customPinyin } = need('pinyin-pro');
const report = !!process.env.REPORT;

// ---- the sources ----------------------------------------------------------------------------------------------------
const provinces = read('provinces.json'), prefectures = read('cities.json'), areas = read('areas.json');
const han = /[\u4e00-\u9fff]/;
const gn = Object.values(read('cities500.json')).filter((c) => c.countrycode === 'CN')
  .map((c) => ({ en: c.name.replace(/\u2019/g, "'"), adm: c.admin1code, pop: c.population, lat: c.latitude, lon: c.longitude, zh: c.alternatenames.filter((a) => han.test(a)), latin: c.alternatenames.filter((a) => !han.test(a)) }));

// GeoNames' own number for each province (its admin1 code), by the official two-digit code.
const ADM = { 11: '22', 12: '28', 13: '10', 14: '24', 15: '20', 21: '19', 22: '05', 23: '08', 31: '23', 32: '04', 33: '02', 34: '01', 35: '07', 36: '03', 37: '25', 41: '09', 42: '12', 43: '11', 44: '30', 45: '16', 46: '31', 50: '33', 51: '32', 52: '18', 53: '29', 54: '14', 61: '26', 62: '15', 63: '06', 64: '21', 65: '13' };
// Provinces whose prefectures are several hundred kilometres across.
const WIDE = new Set(['15', '54', '62', '63', '65', '23', '51', '53']);

const km = (a, b) => {
  const dy = (a.lat - b.lat) * 111.19, dx = (a.lon - b.lon) * 111.19 * Math.cos((a.lat * Math.PI) / 180);
  return Math.hypot(dx, dy);
};
const norm = (s) => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^a-z]/gi, '').toLowerCase();

// ---- the names --------------------------------------------------------------------------------------------------------
// The peoples named in the titles of autonomous counties and banners: 长阳土家族自治县 is called 长阳.
const PEOPLE = '蒙古|维吾尔|哈萨克|柯尔克孜|塔吉克|乌孜别克|俄罗斯|塔塔尔|达斡尔|鄂温克|鄂伦春|土家|布依|朝鲜|哈尼|傈僳|拉祜|东乡|纳西|景颇|仫佬|布朗|撒拉|毛南|仡佬|锡伯|阿昌|普米|德昂|保安|裕固|独龙|赫哲|门巴|珞巴|基诺|高山|满|回|藏|苗|彝|壮|侗|瑶|白|傣|黎|佤|畲|水|土|羌|怒|京|汉|各';
const people = new RegExp(`(?:${PEOPLE})族$`);
/** The name people say: 商丘市 is 商丘, 夏邑县 is 夏邑, 泗县 stays 泗县, 长阳土家族自治县 is 长阳, 阿拉善左旗 stays whole. */
const short = (full) => {
  let m;
  if ((m = full.match(/^(.+)自治[县旗]$/))) {
    let s = m[1];
    while (people.test(s) && s.replace(people, '').length > 0) s = s.replace(people, '');
    return s.replace(/族$/, '');
  }
  if ((m = full.match(/^(.{2,})(?:矿区|新区|林区|特区)$/))) return m[1]; // 峰峰矿区 is 峰峰, 滨海新区 滨海
  if ((m = full.match(/^(.{2,})区$/))) return people.test(m[1]) && m[1].replace(people, '').length > 1 ? m[1].replace(people, '') : m[1]; // 管城回族区 is 管城
  if ((m = full.match(/^(.{2,})(?:市|县)$/))) return m[1];
  return full;
};

const targets = [];
const major = new Map(); // official code -> the municipality or prefecture-level city
for (const p of provinces) {
  if (!p.name.endsWith('市')) continue;
  const t = { full: p.name, zh: short(p.name), prov: p.code, major: true };
  targets.push(t);
  major.set(p.code, t);
}
for (const c of prefectures) {
  if (!c.name.endsWith('市') || c.name === '市辖区') continue;
  const t = { full: c.name, zh: short(c.name), prov: c.provinceCode, major: true };
  targets.push(t);
  major.set(c.code, t);
}
const GENERIC = new Set(['市辖区', '城区', '郊区', '矿区', '新城区', '城关区', '市中区', '开发区']);
for (const a of areas) {
  if (GENERIC.has(a.name) || !/(市|县|旗|区)$/.test(a.name)) continue;
  targets.push({ full: a.name, zh: short(a.name), prov: a.provinceCode, major: false, district: /区$/.test(a.name) && !/(林区|特区)$/.test(a.name), parent: major.get(a.cityCode) ?? major.get(a.provinceCode) });
}

// ---- the English names ---------------------------------------------------------------------------------------------
// Place names pinyin-pro reads the everyday way (a character with two readings). Found with REPORT=1, which lists every
// name whose pinyin GeoNames does not know.
const FIXES = { 都: 'dū', 什: 'shí', 歙县: 'shè xiàn', 涡阳: 'guō yáng', 筠连: 'jūn lián', 民乐: 'mín lè', 万柏林: 'wàn bǎi lín', 乐亭: 'lào tíng', 乐陵: 'lào líng', 乐清: 'yuè qīng', 蔚县: 'yù xiàn', 大城: 'dà chéng', 繁峙: 'fán shì', 洪洞: 'hóng tóng', 闵行: 'mǐn háng', 浚县: 'xùn xiàn', 泌阳: 'bì yáng', 大埔: 'dà bù', 红寺堡: 'hóng sì bǔ', 吴堡: 'wú bǔ', 尉犁: 'yù lí', 六合: 'lù hé', 珲春: 'hún chūn', 犍为: 'qián wéi', 东阿: 'dōng ē', 单县: 'shàn xiàn', 莘县: 'shēn xiàn', 黟县: 'yī xiàn', 盱眙: 'xū yí', 荥经: 'yíng jīng' };
customPinyin(FIXES);
const syllables = (zh) => pinyin(zh, { toneType: 'none', type: 'array' }).map((x) => x.toLowerCase());
/** 商丘 is Shangqiu, 西安 Xi'an (the apostrophe before a, o and e), 吕梁 Lüliang. */
const pinyinName = (zh) => {
  const s = syllables(zh).map((x, i) => (i > 0 && /^[aoe]/.test(x) ? `'${x}` : x)).join('');
  return s[0].toUpperCase() + s.slice(1);
};
// Names the world knows in another spelling than pinyin.
const EN = { 呼和浩特: 'Hohhot', 鄂尔多斯: 'Ordos', 呼伦贝尔: 'Hulunbuir', 巴彦淖尔: 'Bayannur', 乌兰察布: 'Ulanqab', 哈尔滨: 'Harbin', 齐齐哈尔: 'Qiqihar', 拉萨: 'Lhasa', 日喀则: 'Xigazê', 昌都: 'Qamdo', 林芝: 'Nyingchi', 那曲: 'Nagqu', 乌鲁木齐: 'Ürümqi', 克拉玛依: 'Karamay', 吐鲁番: 'Turpan', 喀什: 'Kashgar', 和田: 'Hotan', 库尔勒: 'Korla', 阿克苏: 'Aksu', 阿勒泰: 'Altay', 库车: 'Kuqa', 阿图什: 'Artux', 霍尔果斯: 'Khorgas', 格尔木: 'Golmud', 鄂州: 'Ezhou', 锡林浩特: 'Xilinhot', 乌兰浩特: 'Ulanhot', 二连浩特: 'Erenhot', 扎兰屯: 'Zalantun', 额尔古纳: 'Ergun', 阿尔山: 'Arxan', 霍林郭勒: 'Holingol', 香格里拉: 'Shangri-La' };

// ---- placing them ---------------------------------------------------------------------------------------------------
const byName = new Map();
for (const g of gn) for (const z of g.zh) {
  const key = `${g.adm}/${z}`;
  if (!byName.has(key)) byName.set(key, []);
  byName.get(key).push(g);
}
const byLatin = new Map();
for (const g of gn) byLatin.set(g.adm, [...(byLatin.get(g.adm) ?? []), g]);
const left = [], notes = [];
const place = (t) => {
  // 达尔罕茂明安联合旗: a name of six characters or more does not fit where the city is shown, and people there say a
  // short form this list does not know
  if (t.zh.length > 5) return left.push(`${t.full}: too long a name to show`), false;
  const far = WIDE.has(t.prov) ? 600 : 300;
  const fits = (g) => t.major || !t.parent?.lat || km(g, t.parent) <= far;
  // its full name (商丘市) says more than the short one (商丘), which a town elsewhere in the province may share
  let found = [];
  for (const name of t.zh === t.full ? [t.full] : [t.full, t.zh]) {
    found = (byName.get(`${ADM[t.prov]}/${name}`) ?? []).filter(fits).sort((a, b) => b.pop - a.pop);
    if (found.length) break;
  }
  // the seat of a county is often listed as its town: 夏邑城关镇
  if (!found.length && !t.major) found = [`${t.zh}城关镇`, `${t.full}城关镇`, `${t.zh}城关`, `${t.zh}镇`].flatMap((name) => byName.get(`${ADM[t.prov]}/${name}`) ?? []).filter(fits).sort((a, b) => b.pop - a.pop);
  // or only under its Latin name: then a town of some size whose name is the pinyin of this one
  if (!found.length && !t.major) {
    const want = new Set([norm(pinyinName(t.zh)), norm(pinyinName(t.full))]);
    found = (byLatin.get(ADM[t.prov]) ?? []).filter((g) => want.has(norm(g.en)) && g.pop >= 20000).filter(fits).sort((a, b) => b.pop - a.pop);
    if (found.length) t.latin = true;
  }
  if (!found.length) return left.push(`${t.full}: not found`), false;
  // several places carry the name: they are one town when they lie together; otherwise the large one, if one is
  const apart = found.filter((g) => km(g, found[0]) > 40);
  if (apart.length && !(found[0].pop >= 50000 && apart.every((g) => g.pop * 5 <= found[0].pop))) return left.push(`${t.full}: ${found.length} places of that name, ${km(apart[0], found[0]).toFixed(0)} km apart`), false;
  const g = found[0];
  const py = pinyinName(t.zh), known = [g.en, ...g.latin].map(norm);
  const tail = t.zh === t.full ? '' : norm(syllables(t.full.slice(-1))[0]);
  const sure = known.some((k) => k === norm(py) || k === norm(py) + tail || k === norm(pinyinName(t.full)));
  let en = py;
  if (EN[t.zh]) en = EN[t.zh];
  else if (norm(g.en) !== norm(py) && !sure) notes.push(`pinyin ${t.full}: ${py}? GeoNames has ${g.en}${g.latin.length ? ` (${g.latin.slice(0, 6).join(', ')})` : ''}`);
  if (!EN[t.zh] && /[都乐什长重朝行堡泊尉蔚单六阿大柏荥枞盱眙莘浚泌铅洞牟番埔厦圩会解蚌台丽涪綦颍繁郏鄄兖莒郯朐藁陉蠡涿滦盂隰峙岢岚猗勐栎邛犍筠珙郫阆仡佬畲]/.test(t.zh)) notes.push(`read   ${t.zh} ${en} (${g.en})`);
  if (t.major && norm(g.en) !== norm(en)) notes.push(`major  ${t.zh}: ${en}, GeoNames calls it ${g.en}`);
  Object.assign(t, { en, lat: g.lat, lon: g.lon, pop: g.pop });
  return true;
};
const lost = targets.filter((x) => x.major).filter((t) => !place(t));
if (lost.length) throw new Error(`no place for ${lost.map((t) => t.full).join(', ')}`);
const placed = targets.filter((t) => t.major);
for (const t of targets.filter((x) => !x.major)) {
  if (!place(t)) continue;
  // a district is its city unless it lies well outside it
  if (t.district && t.parent?.lat && km(t, t.parent) < 30) continue;
  placed.push(t);
}

// ---- one name, one place ----------------------------------------------------------------------------------------------
// Two places with one Chinese name (there are a few counties and districts called alike in different provinces): the
// major one stays, then a city before a county; of two others neither does, since a search could not tell them apart.
const byZh = new Map();
for (const t of placed) byZh.set(t.zh, [...(byZh.get(t.zh) ?? []), t]);
const out = [];
for (const [zh, ts] of byZh) {
  const big = ts.filter((t) => t.major);
  if (big.length > 1) throw new Error(`two major places called ${zh}`);
  if (big.length === 1) out.push(big[0]);
  else if (ts.length === 1) out.push(ts[0]);
  else if (ts.filter((t) => t.full.endsWith('市')).length === 1) out.push(ts.find((t) => t.full.endsWith('市'))); // 临夏市, not 临夏县
  else notes.push(`twins  ${zh}: ${ts.map((t) => t.full).join(', ')} (neither is listed)`);
}
// places standing on one spot (a county seated in its city): the major one is enough
const final = out.filter((t) => t.major || !out.some((o) => o !== t && (o.major || o.zh < t.zh) && km(o, t) < 3));
final.sort((a, b) => (a.major === b.major ? a.prov.localeCompare(b.prov) || a.zh.localeCompare(b.zh, 'zh') : a.major ? -1 : 1));

for (const t of final) {
  if (!(t.lat > 15 && t.lat < 54 && t.lon > 73 && t.lon < 136)) throw new Error(`${t.zh} is not in China: ${t.lat}, ${t.lon}`);
  if (/[|;]/.test(t.en + t.zh)) throw new Error(`a separator in ${t.zh} / ${t.en}`);
}
// an apostrophe (Xi'an) would end the Dart string
const row = (t) => `${t.en.replace(/'/g, "\\'")}|${t.zh}|${t.lat.toFixed(2)}|${t.lon.toFixed(2)}`;
const nMajor = final.filter((t) => t.major).length;
const dart = `// GENERATED by tool/cn_cities.mjs. Do not edit by hand: change the tool and run it again.
//
// The cities and counties of mainland China, so a shared location there is named by its own city (0.300.1). The names
// are the official ones (Administrative-divisions-of-China by modood); the places are GeoNames' (CC BY 4.0,
// https://www.geonames.org, credited in the app's licences).
// ignore_for_file: constant_identifier_names

/// The ${nMajor} municipalities and prefecture-level cities, "English|中文|latitude|longitude" joined by ";".
const CN_MAJOR =
    '${final.filter((t) => t.major).map(row).join(';')}';

/// ${final.length - nMajor} county-level cities, counties, banners and outlying districts, in the same form.
const CN_MINOR =
    '${final.filter((t) => !t.major).map(row).join(';')}';
`;
writeFileSync(join(root, 'lib/core/cn_cities.g.dart'), dart);

console.log(`${final.length} places: ${nMajor} major, ${final.length - nMajor} minor; ${left.length} left out`);
if (report) {
  console.log(notes.join('\n'));
  console.log(`\nleft out:\n${left.join('\n')}`);
}
