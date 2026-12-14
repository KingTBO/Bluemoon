// Sends a fresh TestFlight build to the external testers on its own, so nobody has to do it by hand in App Store Connect.
// The iOS action runs this after the upload (job "external" in .github/workflows/ios.yml). It:
//   1. waits until Apple has processed the build (usually 5 to 30 minutes),
//   2. writes "What to Test" from CHANGELOG.md: every feature, fix, design, copy and performance line since the build the
//      external testers have now (chore and docs lines are left out; testers do not see them),
//   3. adds the build to the external TestFlight group,
//   4. submits it for TestFlight App Review,
//   5. takes older builds that are still only WAITING for review out of the way (marks them expired), so Apple's
//      reviewers look at the newest build and not at one that is already out of date. Apple's API cannot withdraw a
//      review (only the website can), so expiring is the one way the API has. A build that is IN review, approved or
//      in testing is never touched.
// Nothing here ever fails the upload: every problem is printed as a notice and the job ends.
//
// Usage: node testflight_external.mjs <AuthKey .p8> <bundle id> <marketing version> <build number> <app version>
// Environment: ASC_KEY_ID, ASC_ISSUER_ID; optional TESTFLIGHT_GROUP (the external group's name, needed only when the app
// has more than one external group), EXPIRE_SUPERSEDED=false to leave older waiting builds alone, WAIT_MINUTES (75),
// EDITION=cn for the China edition 轻伴 (.github/workflows/ios-cn.yml): its What to Test is in 中文 (zh-Hans), and keeps
// 轻伴's own lines and the shared ones while leaving out what only Bluemoon has.
import { readFileSync, appendFileSync } from 'node:fs';
import { createPrivateKey, sign } from 'node:crypto';

const [keyPath, bundleId, marketing, buildNo, appVersion] = process.argv.slice(2);
const kid = process.env.ASC_KEY_ID, iss = process.env.ASC_ISSUER_ID;
const groupName = process.env.TESTFLIGHT_GROUP?.trim() || '';
const expireOld = process.env.EXPIRE_SUPERSEDED !== 'false';
const waitMinutes = Number(process.env.WAIT_MINUTES || 75);
const edition = process.env.EDITION === 'cn' ? 'cn' : 'global';

const note = (m) => console.log(`::notice::${m}`);
const warn = (m) => console.log(`::warning::${m}`);
const summary = (m) => process.env.GITHUB_STEP_SUMMARY && appendFileSync(process.env.GITHUB_STEP_SUMMARY, `${m}\n`);

// --- App Store Connect API -------------------------------------------------------------------------------------------
const b64 = (x) => Buffer.from(typeof x === 'string' ? x : JSON.stringify(x)).toString('base64url');
let key = null;
let tok = null, tokAt = 0;
function token() {
  const now = Math.floor(Date.now() / 1000);
  if (tok && now - tokAt < 900) return tok; // Apple accepts at most 20 minutes; renew well before
  key ??= createPrivateKey(readFileSync(keyPath));
  const head = b64({ alg: 'ES256', kid, typ: 'JWT' });
  const body = b64({ iss, iat: now, exp: now + 1200, aud: 'appstoreconnect-v1' });
  const sig = sign('sha256', Buffer.from(`${head}.${body}`), { key, dsaEncoding: 'ieee-p1363' }).toString('base64url');
  tok = `${head}.${body}.${sig}`; tokAt = now;
  return tok;
}
const api = process.env.ASC_API_BASE || 'https://api.appstoreconnect.apple.com/v1'; // a stand-in server in tests
class ApiError extends Error { constructor(m, status, body) { super(m); this.status = status; this.body = body; } }
async function call(method, path, body) {
  const url = path.startsWith('http') ? path : `${api}${path}`;
  const r = await fetch(url, {
    method,
    headers: { Authorization: `Bearer ${token()}`, ...(body ? { 'Content-Type': 'application/json' } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (!r.ok) {
    const text = await r.text();
    let detail = text;
    try { detail = JSON.parse(text).errors.map((e) => `${e.code}: ${e.detail ?? e.title}`).join('; '); } catch {}
    throw new ApiError(`${method} ${url.replace(api, '')}: HTTP ${r.status} ${detail}`, r.status, text);
  }
  return r.status === 204 ? null : r.json();
}
const sleep = (ms) => new Promise((res) => setTimeout(res, ms));

// --- What to Test, from CHANGELOG.md ---------------------------------------------------------------------------------
const cmp = (a, b) => {
  const x = a.split('.').map(Number), y = b.split('.').map(Number);
  for (let i = 0; i < 3; i++) if ((x[i] || 0) !== (y[i] || 0)) return (x[i] || 0) - (y[i] || 0);
  return 0;
};
const SHOWN = ['feature', 'fix', 'design', 'copy', 'performance'];
function plain(s) {
  return s
    .replace(/\[([^\]]+)\]\([^)]+\)/g, '$1') // links -> their words
    .replace(/[*`]/g, '')
    .replace(/^(Native|App): /, '')
    .replace(/\s*\(?\/mnt\/project-files\/\S+\)?/g, '') // our own file paths mean nothing to testers
    .replace(/\s*\(?https?:\/\/\S+\)?/g, '')
    .replace(/\s+/g, ' ')
    .trim();
}
function firstSentence(s) {
  const m = s.match(/^(.+?[.!?])(\s|$)/);
  let out = m ? m[1] : s;
  if (out.length > 220) out = `${out.slice(0, 217).replace(/\s+\S*$/, '')}…`;
  return out;
}
// A line about the China edition 轻伴 alone never reaches Bluemoon's testers: the two apps are kept apart (Tengbo,
// 2026-12-06: "轻伴的update写在了bluemoon上面 我们需要把这两个完全区分开来"). Such a line starts with 轻伴 or
// names the China edition in its first sentence (the one testers see), unless that sentence names Bluemoon too, as a
// change to both does ("... in both Bluemoon and 轻伴"). Rule in CHANGELOG.md, top.
export const cnOnly = (s) => {
  const f = firstSentence(plain(s));
  return (/^轻伴/.test(f) || /China edition/i.test(f)) && !/Bluemoon/.test(f);
};
// What only Bluemoon has never reaches 轻伴's testers (Tengbo, 2026-12-06: keep the two apart): a first sentence that names
// Bluemoon, or a feature the China edition leaves out, and not 轻伴 too.
export const globalOnly = (s) => {
  const f = firstSentence(plain(s));
  return !/轻伴|China edition/i.test(f)
    && /Bluemoon|Ramadan|Qibla|prayer|Android|Google|Firebase|WhatsApp|Sign in with Apple|Apple sign-in|email link|English|Import/i.test(f);
};
// 轻伴's own lines lose their "轻伴 (China edition):" start in 轻伴's own notes
const cnPlain = (s) => {
  const t = s.replace(/^轻伴\s*(\(China edition\))?\s*[:：,]?\s*/, '');
  return t.charAt(0).toUpperCase() + t.slice(1);
};
const ZH = { feature: '新功能', fix: '修复', design: '设计', copy: '文字', performance: '性能' };
export function whatToTest(changelog, from, to, build, ed = 'global') {
  const cn = ed === 'cn';
  const sections = [];
  let cur = null;
  for (const line of changelog.split('\n')) {
    const h = line.match(/^## (\d+\.\d+\.\d+)\s*$/);
    if (h) { cur = { v: h[1], items: [] }; sections.push(cur); continue; }
    const it = cur && line.match(/^- \*\*([a-z]+)\*\*\s+(.*)$/);
    if (!it || !SHOWN.includes(it[1]) || /^(Server|Tests?|CI|Web app)\b/.test(it[2])) continue;
    if (cn ? globalOnly(it[2]) : cnOnly(it[2])) continue;
    const words = firstSentence(cn ? cnPlain(plain(it[2])) : plain(it[2]));
    cur.items.push(cn ? `• ${ZH[it[1]]}：${words}` : `• ${it[1][0].toUpperCase()}${it[1].slice(1)}: ${words}`);
  }
  const picked = sections.filter((s) => cmp(s.v, to) <= 0 && (from ? cmp(s.v, from) > 0 : s.v === to) && s.items.length);
  let text = `${cn ? '轻伴' : 'Bluemoon'} ${to} (${build})\n`;
  if (cn) text += from && cmp(from, to) < 0 ? `自 ${from} 以来的更新：\n` : '本版更新：\n';
  else text += from && cmp(from, to) < 0 ? `What's new since ${from}:\n` : "What's new:\n";
  for (const s of picked) {
    const block = `\n${s.v}\n${s.items.join('\n')}\n`;
    if ((text + block).length > 3900) { text += cn ? '\n…还有更多。\n' : '\n…and more. Full list: github.com/KingTBO/Bluemoon/blob/main/CHANGELOG.md\n'; break; }
    text += block;
  }
  if (!picked.length) text += cn ? '\n小修复和细节打磨。\n' : '\nSmall fixes and polish.\n';
  return text.trim();
}

// --- main ----------------------------------------------------------------------------------------------------------------
async function main() {
  if (!keyPath || !bundleId || !marketing || !buildNo || !appVersion || !kid || !iss) {
    console.error('usage: ASC_KEY_ID=… ASC_ISSUER_ID=… node testflight_external.mjs AuthKey.p8 bundleId marketing buildNo appVersion');
    process.exit(2);
  }
  const apps = await call('GET', `/apps?filter[bundleId]=${encodeURIComponent(bundleId)}&fields[apps]=name,bundleId`);
  const app = apps.data.find((a) => a.attributes.bundleId === bundleId);
  if (!app) return warn(`No App Store Connect app with bundle id ${bundleId}.`);

  // the external group
  const groups = (await call('GET', `/apps/${app.id}/betaGroups?limit=200&fields[betaGroups]=name,isInternalGroup,publicLinkEnabled,hasAccessToAllBuilds`)).data;
  const external = groups.filter((g) => !g.attributes.isInternalGroup);
  console.log(`TestFlight groups: ${groups.map((g) => `"${g.attributes.name}" (${g.attributes.isInternalGroup ? 'internal' : 'external'})`).join(', ')}`);
  let group = groupName ? external.find((g) => g.attributes.name.toLowerCase() === groupName.toLowerCase()) : external.length === 1 ? external[0] : null;
  if (!group) {
    return warn(groupName
      ? `No external TestFlight group named "${groupName}". External groups: ${external.map((g) => g.attributes.name).join(', ') || 'none'}.`
      : `${external.length} external TestFlight groups (${external.map((g) => g.attributes.name).join(', ') || 'none'}); set the repository variable TESTFLIGHT_GROUP to the one testers are in.`);
  }
  console.log(`External group: "${group.attributes.name}".`);

  // wait for this build to be processed
  const q = `/builds?filter[app]=${app.id}&filter[version]=${encodeURIComponent(buildNo)}&filter[preReleaseVersion.version]=${encodeURIComponent(marketing)}`
    + '&include=buildBetaDetail&fields[builds]=version,processingState,expired,uploadedDate,buildBetaDetail&fields[buildBetaDetails]=externalBuildState,internalBuildState';
  const deadline = Date.now() + waitMinutes * 60_000;
  let build, detail;
  // 轻伴's builds came back VALID but without their beta details in `included` (2026-12-09, build 152), so the wait never
  // ended: ask for the details straight from the build then, and if Apple still gives none, go on without them.
  const betaDetail = async (id) => (await call('GET', `/builds/${id}/buildBetaDetail?fields[buildBetaDetails]=externalBuildState`).catch(() => null))?.data ?? null;
  const extState = async () => {
    const r = await call('GET', q);
    const d = r.included?.find((i) => i.type === 'buildBetaDetails') ?? (r.data[0] ? await betaDetail(r.data[0].id) : null);
    return d?.attributes?.externalBuildState;
  };
  for (;;) {
    const r = await call('GET', q);
    build = r.data[0];
    detail = build && r.included?.find((i) => i.type === 'buildBetaDetails');
    const st = build?.attributes.processingState;
    if (st === 'VALID' && !detail) {
      detail = await betaDetail(build.id);
      if (!detail) { console.log(`${marketing} (${buildNo}) is processed; Apple gave no beta details, going on without them.`); detail = { attributes: { externalBuildState: 'UNKNOWN' } }; break; }
    }
    if (st === 'VALID' && detail && detail.attributes.externalBuildState !== 'PROCESSING') break;
    if (st === 'FAILED' || st === 'INVALID') return warn(`Apple could not process ${marketing} (${buildNo}): ${st}.`);
    if (Date.now() > deadline) return warn(`${marketing} (${buildNo}) was still processing after ${waitMinutes} minutes; send it to external testers by hand, or the next upload will go instead.`);
    console.log(`${new Date().toISOString().slice(11, 19)} ${marketing} (${buildNo}): ${build ? `${st}, external ${detail?.attributes.externalBuildState ?? '?'}` : 'not listed yet'}`);
    await sleep(Number(process.env.POLL_MS ?? 30_000));
  }
  let state = detail.attributes.externalBuildState;
  console.log(`${marketing} (${buildNo}) is processed; external state ${state}.`);

  if (state === 'MISSING_EXPORT_COMPLIANCE') {
    // Info.plist already says ITSAppUsesNonExemptEncryption = false; this only covers a build where it was missed
    await call('PATCH', `/builds/${build.id}`, { data: { type: 'builds', id: build.id, attributes: { usesNonExemptEncryption: false } } });
    console.log('Answered export compliance: no non-exempt encryption.');
  }

  // the other builds, newest first, to find what the testers have now and what is waiting
  const list = await call('GET', `/builds?filter[app]=${app.id}&filter[expired]=false&sort=-uploadedDate&limit=60`
    + '&include=buildBetaDetail,preReleaseVersion&fields[builds]=version,uploadedDate,buildBetaDetail,preReleaseVersion'
    + '&fields[buildBetaDetails]=externalBuildState&fields[preReleaseVersions]=version');
  const ext = (b) => list.included?.find((i) => i.type === 'buildBetaDetails' && i.id === b.relationships?.buildBetaDetail?.data?.id)?.attributes.externalBuildState;
  const ver = (b) => list.included?.find((i) => i.type === 'preReleaseVersions' && i.id === b.relationships?.preReleaseVersion?.data?.id)?.attributes.version;
  const others = list.data.filter((b) => b.id !== build.id);
  const live = others.find((b) => ['IN_BETA_TESTING', 'BETA_APPROVED'].includes(ext(b)));

  // What to Test: from the version the external testers have now
  let from = null;
  if (live) {
    const loc = await call('GET', `/builds/${live.id}/betaBuildLocalizations?fields[betaBuildLocalizations]=locale,whatsNew`).catch(() => null);
    from = loc?.data.map((l) => l.attributes.whatsNew?.match(edition === 'cn' ? /轻伴 (\d+\.\d+\.\d+)/ : /Bluemoon (\d+\.\d+\.\d+)/)?.[1]).find(Boolean) ?? ver(live) ?? null;
    console.log(`External testers have ${ver(live)} (${live.attributes.version}), app version ${from ?? 'unknown'}.`);
  }
  const text = whatToTest(readFileSync(new URL('../../CHANGELOG.md', import.meta.url), 'utf8'), from, appVersion, buildNo, edition);
  const locs = (await call('GET', `/builds/${build.id}/betaBuildLocalizations?fields[betaBuildLocalizations]=locale`)).data;
  const locale = edition === 'cn' ? 'zh-Hans' : 'en-US';
  const en = locs.find((l) => l.attributes.locale === locale) ?? locs[0];
  if (en) await call('PATCH', `/betaBuildLocalizations/${en.id}`, { data: { type: 'betaBuildLocalizations', id: en.id, attributes: { whatsNew: text } } });
  else await call('POST', '/betaBuildLocalizations', { data: { type: 'betaBuildLocalizations', attributes: { locale, whatsNew: text }, relationships: { build: { data: { type: 'builds', id: build.id } } } } });
  console.log(`What to Test:\n${text}\n`);

  // the internal group(s) too: 轻伴's valid 0.184.0 builds reached none on their own (2026-12-09), and Apple's API can't
  // add one build to an internal group, so an internal group that doesn't get every build is switched to get them all
  // (App Store Connect: the internal group's "automatic distribution"). Tengbo asked for it: "cant you make that automatic?"
  for (const g of groups.filter((x) => x.attributes.isInternalGroup)) {
    if (g.attributes.hasAccessToAllBuilds) { console.log(`Internal group "${g.attributes.name}" gets every build.`); continue; }
    try {
      await call('PATCH', `/betaGroups/${g.id}`, { data: { type: 'betaGroups', id: g.id, attributes: { hasAccessToAllBuilds: true } } });
      console.log(`Internal group "${g.attributes.name}" now gets every build (it did not).`);
    } catch (e) { warn(`Internal group "${g.attributes.name}" does not get every build and could not be switched: ${e.message}`); }
  }
  // add to the group (testers get it the moment it is approved)
  await call('POST', `/betaGroups/${group.id}/relationships/builds`, { data: [{ type: 'builds', id: build.id }] });
  console.log(`Added to "${group.attributes.name}".`);

  // older builds that are only waiting for review: out of the way
  // older = uploaded earlier, not a lower number: build numbers start at 1 again with each TestFlight version (v0.262.2),
  // so a waiting 0.155.1 (527) is older than 0.262.2 (1)
  const at = (b) => Date.parse(b.attributes.uploadedDate ?? '') || 0;
  const waiting = others.filter((b) => ext(b) === 'WAITING_FOR_BETA_REVIEW' && at(b) < at(build));
  const expire = async () => {
    for (const b of waiting) {
      try {
        await call('PATCH', `/builds/${b.id}`, { data: { type: 'builds', id: b.id, attributes: { expired: true } } });
        console.log(`Expired ${ver(b)} (${b.attributes.version}): it was still waiting for review and ${marketing} (${buildNo}) replaces it.`);
      } catch (e) { warn(`Could not expire ${ver(b)} (${b.attributes.version}): ${e.message}`); }
    }
  };
  if (expireOld && waiting.length) await expire();

  // submit for review
  const fresh = await extState();
  if (['WAITING_FOR_BETA_REVIEW', 'IN_BETA_REVIEW', 'BETA_APPROVED', 'IN_BETA_TESTING'].includes(fresh)) {
    console.log(`Already ${fresh}; nothing to submit.`);
  } else {
    try {
      await call('POST', '/betaAppReviewSubmissions', { data: { type: 'betaAppReviewSubmissions', relationships: { build: { data: { type: 'builds', id: build.id } } } } });
    } catch (e) {
      return warn(`Added ${marketing} (${buildNo}) to "${group.attributes.name}" but Apple refused the review submission: ${e.message}`);
    }
  }
  const after = await extState();
  const msg = `${marketing} (${buildNo}) sent to external testers ("${group.attributes.name}"): ${after === 'BETA_APPROVED' || after === 'IN_BETA_TESTING' ? 'approved at once, testers have it now' : `submitted for TestFlight review (${after})`}.`;
  note(msg);
  summary(`### TestFlight external\n${msg}\n\n**What to Test**\n\n\`\`\`\n${text}\n\`\`\``);
}

if (process.argv[1] && import.meta.url === new URL(`file://${process.argv[1]}`).href) {
  main().catch((e) => { warn(`External TestFlight step stopped: ${e.message}`); });
}
