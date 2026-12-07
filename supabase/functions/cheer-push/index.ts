// Bluemoon: the notification for a Cheer ("Maya is cheering for you now! ✨", the group's name under it), 0.149.0; the words
// come from the table notification_copy (keys cheer, cheer_b to cheer_e: five wordings, one picked at random each time;
// Tengbo edits them in the Table Editor) since 0.154.0 and 0.163.0.
// The app calls this right after a cheer was saved (rpc send_cheer), with the sender's own access token and
// { gid, to, day }. The token is checked here. The notification waits until the app's Undo has passed (5.6 s), then goes
// out only if the cheer is still there, only once per sender, friend and day (cheer_pushes), and only to the friend's
// phones that allow it (push_tokens). It names the sender and the group, never hours or weight.
//
// Google: no service account key exists (the organisation blocks them). This function signs a 5-minute token with
// PUSH_SIGNING_KEY (an Edge Function secret; its public half is uploaded to the workload identity pool "push" by
// mobile/tool/push_setup.sh), trades it at Google's STS, acts as bluemoon-push@bluemoon-fasting for an hour, and sends
// through Firebase Cloud Messaging (Android and, through Apple's push key in Firebase, iPhone). docs/push.md.
// Deploy: supabase functions deploy cheer-push --no-verify-jwt   (the token is verified below)
import { createClient } from 'npm:@supabase/supabase-js@2';

const PROJECT = 'bluemoon-fasting';
const PROVIDER = '//iam.googleapis.com/projects/192911569284/locations/global/workloadIdentityPools/push/providers/supabase';
const SERVICE_ACCOUNT = `bluemoon-push@${PROJECT}.iam.gserviceaccount.com`;
const ISSUER = 'https://bluemoonfast.com/push', AUDIENCE = 'bluemoon-push', SUBJECT = 'cheer-push', KID = 'push-1';
const UNDO_MS = 6500; // the app's Undo toast stays 5.6 s
const FRESH_MS = 10 * 60 * 1000; // a cheer older than this never sends (a late or replayed call)

const reply = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

// ---------- Google access token (kept while it is good) ----------
const b64u = (b: Uint8Array) => btoa(String.fromCharCode(...b)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const enc = new TextEncoder();
let signer: CryptoKey | null = null;
let cached: { token: string; until: number } | null = null;

async function key(): Promise<CryptoKey> {
  if (signer) return signer;
  const raw = Deno.env.get('PUSH_SIGNING_KEY');
  if (!raw) throw new Error('PUSH_SIGNING_KEY is not set');
  // the setup script stores the key file as one base64 line; a pasted PEM works too
  const pem = raw.includes('BEGIN') ? raw : atob(raw.trim());
  const der = Uint8Array.from(atob(pem.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '')), (c) => c.charCodeAt(0));
  signer = await crypto.subtle.importKey('pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  return signer;
}

async function selfToken(): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const head = b64u(enc.encode(JSON.stringify({ alg: 'RS256', typ: 'JWT', kid: KID })));
  const body = b64u(enc.encode(JSON.stringify({ iss: ISSUER, sub: SUBJECT, aud: AUDIENCE, iat: now - 30, exp: now + 300 })));
  const sig = new Uint8Array(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', await key(), enc.encode(`${head}.${body}`)));
  return `${head}.${body}.${b64u(sig)}`;
}

async function googleToken(): Promise<string> {
  if (cached && cached.until > Date.now() + 120_000) return cached.token;
  const sts = await fetch('https://sts.googleapis.com/v1/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:token-exchange',
      audience: PROVIDER,
      scope: 'https://www.googleapis.com/auth/cloud-platform',
      requested_token_type: 'urn:ietf:params:oauth:token-type:access_token',
      subject_token_type: 'urn:ietf:params:oauth:token-type:jwt',
      subject_token: await selfToken(),
    }),
  });
  const fed = await sts.json();
  if (!sts.ok || !fed.access_token) throw new Error(`sts ${sts.status} ${JSON.stringify(fed)}`);
  const act = await fetch(`https://iamcredentials.googleapis.com/v1/projects/-/serviceAccounts/${SERVICE_ACCOUNT}:generateAccessToken`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${fed.access_token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ scope: ['https://www.googleapis.com/auth/firebase.messaging'], lifetime: '3600s' }),
  });
  const sa = await act.json();
  if (!act.ok || !sa.accessToken) throw new Error(`iamcredentials ${act.status} ${JSON.stringify(sa)}`);
  cached = { token: sa.accessToken, until: Date.parse(sa.expireTime) || Date.now() + 3_000_000 };
  return cached.token;
}

// ---------- the words (the friend's own language) ----------
// Tengbo's own from notification_copy (supabase/notification_copy.sql) when the row is there, active and has a title;
// otherwise the built-in words. {name} and {group} are filled in.
// Since 0.163.0 there are five wordings of a cheer (keys cheer, cheer_b ... cheer_e). Each cheer picks one at random from the
// ones that are active in the friend's language; [roll] (0 up to 1) is the pick, so all of one person's phones get the same.
type Copy = Record<string, { title: string; body: string }[]>;
export function words(lang: string, name: string, group: string, copy: Copy = {}, roll: number = Math.random()) {
  const own = (copy[lang === 'zh' ? 'zh' : 'en'] ?? []).filter((r) => r.title?.trim());
  // Tengbo's own words (2026-12-05): "{name} is cheering for you now! ✨"
  const t = own.length
    ? own[Math.min(own.length - 1, Math.floor(roll * own.length))]
    : lang === 'zh' ? { title: '{name} 正在为你加油！✨', body: '{group}' } : { title: '{name} is cheering for you now! ✨', body: '{group}' };
  const fill = (x: string) => x.replace(/\{(name|group)\}/g, (_, k) => (k === 'name' ? name : group));
  return { title: fill(t.title), body: fill(t.body ?? '') };
}

// deno-lint-ignore no-explicit-any
async function cheerCopy(admin: any): Promise<Copy> {
  try {
    const { data } = await admin.from('notification_copy').select('key, lang, title, body').like('key', 'cheer%').eq('active', true).order('key');
    const out: Copy = {};
    for (const r of (data ?? []) as { key: string; lang: string; title: string; body: string }[]) {
      if (!/^cheer(_[a-z])?$/.test(r.key)) continue; // only the cheer wordings, never check or check_care
      (out[r.lang] ??= []).push({ title: r.title, body: r.body });
    }
    return out;
  } catch (_) {
    return {}; // the table isn't there yet: the built-in words
  }
}

// ---------- one cheer ----------
// deno-lint-ignore no-explicit-any
async function send(admin: any, from: string, gid: string, to: string, day: string) {
  await sleep(UNDO_MS);
  const { data: cheer } = await admin.from('cheers').select('created_at')
    .eq('group_id', gid).eq('from_user', from).eq('to_user', to).eq('day', day).maybeSingle();
  if (!cheer) return 'withdrawn';
  if (Date.now() - Date.parse(cheer.created_at) > FRESH_MS) return 'old';
  const { data: members } = await admin.from('group_members').select('user_id').eq('group_id', gid).in('user_id', [from, to]);
  if ((members?.length ?? 0) < 2) return 'not_members';
  const { data: phones } = await admin.from('push_tokens').select('token, lang').eq('user_id', to).eq('cheers', true);
  if (!phones?.length) return 'no_phones';
  // once per sender, friend and day, even after Undo and Cheer again
  const { error: dup } = await admin.from('cheer_pushes').insert({ group_id: gid, from_user: from, to_user: to, day });
  if (dup) return 'already_sent';
  const [{ data: prof }, { data: group }] = await Promise.all([
    admin.from('profiles').select('display_name').eq('user_id', from).maybeSingle(),
    admin.from('groups').select('name').eq('id', gid).maybeSingle(),
  ]);
  const name = prof?.display_name ?? '', gname = group?.name ?? '';
  if (!name) return 'no_name';

  const [token, copy] = await Promise.all([googleToken(), cheerCopy(admin)]);
  let sent = 0;
  const roll = Math.random(); // one pick for this cheer, so a person's phones all show the same wording
  for (const p of phones) {
    const w = words(p.lang, name, gname, copy, roll);
    // the cheer's own sound, Tengbo's pick of 0.171.0 (docs/sounds.md): the channel 'cheers2' carries it on Android
    // (a channel's sound is fixed once made), Library/Sounds/bm_cheer2.wav on iPhone; an app older than 0.171.0 has neither
    // and plays the phone's default sound
    const r = await fetch(`https://fcm.googleapis.com/v1/projects/${PROJECT}/messages:send`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        message: {
          token: p.token,
          notification: w,
          data: { kind: 'cheer', gid },
          android: { notification: { channel_id: 'cheers2', icon: 'ic_cheer', color: '#FFD60A', tag: `cheer-${gid}-${from}` } },
          apns: { headers: { 'apns-collapse-id': `cheer-${gid}-${from}`.slice(0, 64) }, payload: { aps: { sound: 'bm_cheer2.wav', 'thread-id': gid } } },
        },
      }),
    });
    if (r.ok) { sent++; continue; }
    const err = await r.text();
    // the app was removed or the token is stale: forget that phone
    if (r.status === 404 || err.includes('UNREGISTERED') || (r.status === 400 && err.includes('registration token'))) {
      await admin.from('push_tokens').delete().eq('token', p.token);
    } else {
      console.error('fcm', r.status, err.slice(0, 500));
    }
  }
  // nothing reached a phone (e.g. Apple's key in Firebase was wrong): forget the mark, so a cheer later today can try again
  if (!sent) await admin.from('cheer_pushes').delete().eq('group_id', gid).eq('from_user', from).eq('to_user', to).eq('day', day);
  return `sent ${sent}/${phones.length}`;
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return reply(405, { error: 'method' });
  const jwt = (req.headers.get('Authorization') || '').replace(/^Bearer\s+/i, '');
  if (!jwt) return reply(401, { error: 'signed out' });
  const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data, error } = await admin.auth.getUser(jwt);
  if (error || !data?.user) return reply(401, { error: 'signed out' });

  let b: { gid?: string; to?: string; day?: string };
  try {
    b = await req.json();
  } catch {
    return reply(400, { error: 'body' });
  }
  const { gid = '', to = '', day = '' } = b;
  if (!uuid.test(gid) || !uuid.test(to) || !/^\d{4}-\d{2}-\d{2}$/.test(day) || to === data.user.id) return reply(400, { error: 'bad' });

  // answer at once; the notification waits for the Undo window in the background
  const job = send(admin, data.user.id, gid, to, day).then((r) => console.log('cheer-push', r)).catch((e) => console.error('cheer-push', String(e)));
  // deno-lint-ignore no-explicit-any
  const rt = (globalThis as any).EdgeRuntime;
  if (rt?.waitUntil) rt.waitUntil(job);
  else await job;
  return reply(202, { ok: true });
});
