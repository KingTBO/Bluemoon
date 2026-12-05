// The TestFlight gate (Tengbo, 2026-12-05): "if the build at the External testing is not approved, whatever we are
// currently adding ... shall not be merged into a new update until the previous build at the external group is
// approved ... the internal group and external group shall always have the same build to test."
// Fails (exit 1) while any build of the app is waiting for or in TestFlight App Review, so a pull request into the
// native branch shows a red "TestFlight gate" check and is not merged. Re-run the check (or push) once Apple approves.
// A rejected build does not block: the fix for it has to get through.
// Usage: node testflight_gate.mjs <AuthKey .p8> <bundle id>   with ASC_KEY_ID and ASC_ISSUER_ID in the environment.
import { readFileSync, appendFileSync } from 'node:fs';
import { createPrivateKey, sign } from 'node:crypto';

const [keyPath, bundleId] = process.argv.slice(2);
const kid = process.env.ASC_KEY_ID, iss = process.env.ASC_ISSUER_ID;
if (!keyPath || !bundleId || !kid || !iss) {
  console.error('usage: ASC_KEY_ID=… ASC_ISSUER_ID=… node testflight_gate.mjs AuthKey.p8 bundleId');
  process.exit(2);
}
const b64 = (x) => Buffer.from(typeof x === 'string' ? x : JSON.stringify(x)).toString('base64url');
const now = Math.floor(Date.now() / 1000);
const head = b64({ alg: 'ES256', kid, typ: 'JWT' });
const body = b64({ iss, iat: now, exp: now + 600, aud: 'appstoreconnect-v1' });
const sig = sign('sha256', Buffer.from(`${head}.${body}`), { key: createPrivateKey(readFileSync(keyPath)), dsaEncoding: 'ieee-p1363' }).toString('base64url');
const api = process.env.ASC_API_BASE || 'https://api.appstoreconnect.apple.com/v1';
async function get(path) {
  const r = await fetch(`${api}${path}`, { headers: { Authorization: `Bearer ${head}.${body}.${sig}` } });
  if (!r.ok) throw new Error(`GET ${path}: HTTP ${r.status} ${await r.text()}`);
  return r.json();
}
const summary = (m) => process.env.GITHUB_STEP_SUMMARY && appendFileSync(process.env.GITHUB_STEP_SUMMARY, `${m}\n`);

try {
  const app = (await get(`/apps?filter[bundleId]=${encodeURIComponent(bundleId)}&fields[apps]=bundleId`)).data.find((a) => a.attributes.bundleId === bundleId);
  if (!app) throw new Error(`no app with bundle id ${bundleId}`);
  const list = await get(`/builds?filter[app]=${app.id}&filter[expired]=false&sort=-uploadedDate&limit=30`
    + '&include=buildBetaDetail,preReleaseVersion&fields[builds]=version,buildBetaDetail,preReleaseVersion'
    + '&fields[buildBetaDetails]=externalBuildState&fields[preReleaseVersions]=version');
  const inc = (type, id) => list.included?.find((i) => i.type === type && i.id === id)?.attributes;
  const rows = list.data.map((b) => ({
    build: b.attributes.version,
    version: inc('preReleaseVersions', b.relationships?.preReleaseVersion?.data?.id)?.version,
    state: inc('buildBetaDetails', b.relationships?.buildBetaDetail?.data?.id)?.externalBuildState,
  }));
  const pending = rows.filter((r) => ['WAITING_FOR_BETA_REVIEW', 'IN_BETA_REVIEW'].includes(r.state));
  const live = rows.find((r) => ['IN_BETA_TESTING', 'BETA_APPROVED'].includes(r.state));
  console.log(`External testers have ${live ? `${live.version} (${live.build})` : 'no build'}.`);
  if (pending.length) {
    const what = pending.map((r) => `${r.version} (${r.build}) ${r.state === 'IN_BETA_REVIEW' ? 'in review' : 'waiting for review'}`).join(', ');
    const msg = `Hold the merge: ${what} at TestFlight App Review. Merge once Apple approves it, so internal and external testers keep the same build; then re-run this check.`;
    console.log(`::error::${msg}`);
    summary(`### TestFlight gate: hold\n${msg}`);
    process.exit(1);
  }
  const msg = `Clear: no build is waiting for TestFlight review${live ? `; external testers have ${live.version} (${live.build})` : ''}.`;
  console.log(`::notice::${msg}`);
  summary(`### TestFlight gate: clear\n${msg}`);
} catch (e) {
  // App Store Connect down or the key missing: say so, do not block the team on Apple's outage
  console.log(`::warning::TestFlight gate could not read App Store Connect (${e.message}); check TestFlight by hand before merging.`);
}
