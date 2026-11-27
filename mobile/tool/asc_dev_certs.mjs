// Removes the "Apple Development" certificates that earlier TestFlight runs left behind in the Apple Developer account.
// On a fresh Mac runner, xcodebuild has no signing key, so `archive -allowProvisioningUpdates` makes a new development
// certificate through the App Store Connect API every run. Apple allows only a few, and once they are used up the archive
// fails ("Your account has reached the maximum number of certificates"). The iOS action runs this before the archive (to
// free a place) and after the upload (to remove the one it just made). Only certificates whose name says they were
// "Created via API" are touched, so a certificate made in Xcode on someone's Mac stays. The TestFlight build is signed
// with Apple's cloud-managed distribution certificate, which this never touches.
// Usage: node asc_dev_certs.mjs <path to AuthKey .p8>   with ASC_KEY_ID and ASC_ISSUER_ID in the environment.
import { readFileSync } from 'node:fs';
import { createPrivateKey, sign } from 'node:crypto';

const [keyPath] = process.argv.slice(2);
const kid = process.env.ASC_KEY_ID, iss = process.env.ASC_ISSUER_ID;
if (!keyPath || !kid || !iss) {
  console.error('usage: ASC_KEY_ID=… ASC_ISSUER_ID=… node asc_dev_certs.mjs AuthKey.p8');
  process.exit(2);
}

const b64 = (x) => Buffer.from(typeof x === 'string' ? x : JSON.stringify(x)).toString('base64url');
function token() {
  const now = Math.floor(Date.now() / 1000);
  const head = b64({ alg: 'ES256', kid, typ: 'JWT' });
  const body = b64({ iss, iat: now, exp: now + 600, aud: 'appstoreconnect-v1' });
  const key = createPrivateKey(readFileSync(keyPath));
  const sig = sign('sha256', Buffer.from(`${head}.${body}`), { key, dsaEncoding: 'ieee-p1363' }).toString('base64url');
  return `${head}.${body}.${sig}`;
}

const api = 'https://api.appstoreconnect.apple.com/v1';
const auth = { Authorization: `Bearer ${token()}` };

async function call(method, url) {
  const r = await fetch(url, { method, headers: auth });
  if (!r.ok) throw new Error(`${method} ${url.replace(api, '')}: HTTP ${r.status} ${await r.text()}`);
  return r.status === 204 ? null : r.json();
}

const fromApi = (c) => /created via api/i.test(`${c.attributes.name} ${c.attributes.displayName ?? ''}`);
const isDev = (c) => ['DEVELOPMENT', 'IOS_DEVELOPMENT'].includes(c.attributes.certificateType);

let url = `${api}/certificates?limit=200&fields[certificates]=name,displayName,certificateType,expirationDate`;
const all = [];
while (url) {
  const page = await call('GET', url);
  all.push(...page.data);
  url = page.links?.next ?? null;
}
const gone = all.filter((c) => isDev(c) && fromApi(c));
console.log(`${all.length} certificates in the account; ${gone.length} development ones made by earlier runs.`);
for (const c of gone) {
  await call('DELETE', `${api}/certificates/${c.id}`);
  console.log(`Removed ${c.attributes.certificateType} "${c.attributes.name}" (expires ${c.attributes.expirationDate}).`);
}
