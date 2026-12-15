// The build number an iPhone upload gets: 1, 2, 3 ... within its TestFlight version, for Bluemoon and 轻伴 each.
// Until v0.262.2 every upload used the workflow's run number, which counts every run on every branch (feature branches,
// pull requests, cancelled runs), so TestFlight showed builds like 513 and 653 (Tengbo, 2026-12-14: "those 653 or 513 is
// a bit too much lol"). Apple lets an iPhone app start its build numbers again for each new version (only macOS needs
// them to climb for ever), so each new TestFlight version (mobile/ios_testflight_version, mobile/ios_cn_testflight_version)
// now starts at 1 and every upload after it takes the next number.
//
//   node tool/build_number.mjs next <AuthKey .p8> <bundle id> <TestFlight version>
//       prints the highest build number App Store Connect has for that version, plus one (1 when it has none). It looks
//       at both the uploads list (which also holds uploads Apple turned down, whose numbers can't be used again) and the
//       builds list. If App Store Connect can't be asked, it tries again (a refused sign-in too, with a fresh token) and
//       then fails, so the upload stops and can be re-run. It never takes the run number instead: on 2026-12-15 one
//       refused sign-in (HTTP 401) made 轻伴's build 718, every later build counted on from there (719, 720), and Apple
//       never lets a version's numbers go back down (Tengbo: "where is that 720 coming from lol"; 0.271.2).
//   node tool/build_number.mjs wait <AuthKey .p8> <bundle id> <TestFlight version> <build number>
//       after an upload, waits until App Store Connect lists it (WAIT_MINUTES, default 10), so the next signing job, which
//       starts the moment this one ends (signing_lock.mjs), counts it and never picks the same number. Never fails.
//
// Runs inside the signing lock (one signing job at a time for both apps), so two uploads never count at the same time.
// Environment: ASC_KEY_ID, ASC_ISSUER_ID; optional WAIT_MINUTES, RETRY_MS, ASC_API_BASE (a stand-in server in tests).
import { readFileSync } from 'node:fs';
import { createPrivateKey, sign } from 'node:crypto';

const [mode, keyPath, bundleId, marketing, wanted] = process.argv.slice(2);
const kid = process.env.ASC_KEY_ID, iss = process.env.ASC_ISSUER_ID;
const api = process.env.ASC_API_BASE || 'https://api.appstoreconnect.apple.com/v1';
const warn = (m) => console.error(`::warning::${m}`);

const b64 = (x) => Buffer.from(typeof x === 'string' ? x : JSON.stringify(x)).toString('base64url');
let key = null;
function token() {
  // a minute back: a runner whose clock runs a little ahead would otherwise sign a token "issued in the future"
  const now = Math.floor(Date.now() / 1000) - 60;
  key ??= createPrivateKey(readFileSync(keyPath));
  const head = b64({ alg: 'ES256', kid, typ: 'JWT' });
  const body = b64({ iss, iat: now, exp: now + 1200, aud: 'appstoreconnect-v1' });
  return `${head}.${body}.${sign('sha256', Buffer.from(`${head}.${body}`), { key, dsaEncoding: 'ieee-p1363' }).toString('base64url')}`;
}
async function get(path) {
  const url = path.startsWith('http') ? path : `${api}${path}`;
  for (let i = 0; ; i++) {
    const r = await fetch(url, { headers: { Authorization: `Bearer ${token()}` } });
    if (r.ok) return r.json();
    // 401 is tried again too: Apple refuses a good token now and then, and each try signs a new one
    if (i >= 4 || (r.status < 500 && r.status !== 429 && r.status !== 401)) throw new Error(`GET ${url.replace(api, '')}: HTTP ${r.status} ${(await r.text()).slice(0, 300)}`);
    await new Promise((s) => setTimeout(s, Number(process.env.RETRY_MS ?? 5000) * (i + 1)));
  }
}
/** Every page of a list. */
async function all(path) {
  const out = [];
  for (let next = path, n = 0; next && n < 20; n++) {
    const r = await get(next);
    out.push(...(r.data || []));
    next = r.links?.next;
  }
  return out;
}
const num = (s) => (/^\d+$/.test(String(s ?? '')) ? Number(s) : null);

/** The build numbers App Store Connect has for this version: uploads (failed ones too) and builds. */
export async function used() {
  const app = (await get(`/apps?filter[bundleId]=${encodeURIComponent(bundleId)}&fields[apps]=bundleId`)).data
    .find((a) => a.attributes.bundleId === bundleId);
  if (!app) throw new Error(`no app ${bundleId} in App Store Connect`);
  const v = encodeURIComponent(marketing);
  const builds = await all(`/builds?filter[app]=${app.id}&filter[preReleaseVersion.version]=${v}&fields[builds]=version&limit=200`);
  const nums = builds.map((b) => num(b.attributes.version));
  // the uploads list (App Store Connect API 4.1) also has uploads that never became a build; older servers lack it
  try {
    const ups = await all(`/apps/${app.id}/buildUploads?limit=200`);
    for (const u of ups) if (u.attributes?.cfBundleShortVersionString === marketing) nums.push(num(u.attributes.cfBundleVersion));
  } catch (e) {
    warn(`build number: the uploads list could not be read, counting builds only (${e.message})`);
  }
  return nums.filter((n) => n !== null);
}

async function main() {
  if (!keyPath || !bundleId || !marketing) throw new Error('usage: build_number.mjs next|wait <AuthKey .p8> <bundle id> <version> [build]');
  if (mode === 'next') {
    // no fallback: a guessed number can only be too high, and a version's numbers never come back down
    let nums;
    try {
      nums = await used();
    } catch (e) {
      throw new Error(`build number: App Store Connect could not be asked (${e.message}). Re-run this job; no number was guessed.`);
    }
    const next = (nums.length ? Math.max(...nums) : 0) + 1;
    console.error(`${bundleId} ${marketing}: ${nums.length ? `highest build so far ${next - 1}` : 'no builds yet'}, this one is ${next}.`);
    console.log(next);
    return;
  }
  if (mode === 'wait') {
    const until = Date.now() + Number(process.env.WAIT_MINUTES || 10) * 60 * 1000;
    while (true) {
      try {
        if ((await used()).includes(Number(wanted))) return console.log(`${marketing} (${wanted}) is listed in App Store Connect.`);
      } catch (e) {
        console.log(`not readable yet: ${e.message}`);
      }
      if (Date.now() > until) return warn(`${marketing} (${wanted}) is not listed in App Store Connect yet; the next upload may need a re-run if it picks the same number.`);
      await new Promise((s) => setTimeout(s, Number(process.env.POLL_MS || 20000)));
    }
  }
  throw new Error(`unknown mode ${mode}`);
}

if (process.argv[1] && import.meta.url === new URL(`file://${process.argv[1]}`).href) {
  main().catch((e) => { console.error(`::error::${e.message}`); process.exit(1); });
}
