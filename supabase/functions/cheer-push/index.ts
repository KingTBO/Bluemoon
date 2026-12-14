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
//
// Since 0.200.0 it also carries Ramadan's two group notifications (supabase/ramadan_push.sql): { kind: 'suhoor', gid, night }
// wakes the group before dawn ("Time for suhoor 🌙"), once per group and night, only to the friends who turned on
// "Wake me for suhoor"; { kind: 'eid', gid, day } sends "Eid Mubarak 🌙" once per sender, group and day to phones that take
// cheers. Both answer at once with what happened, so the app can say so.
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

// The words of a Ramadan notification ([key] suhoor_wake or eid) in each language, from notification_copy when there.
// deno-lint-ignore no-explicit-any
async function keyCopy(admin: any, key: string): Promise<Copy> {
  try {
    const { data } = await admin.from('notification_copy').select('lang, title, body').eq('key', key).eq('active', true);
    const out: Copy = {};
    for (const r of (data ?? []) as { lang: string; title: string; body: string }[]) (out[r.lang] ??= []).push({ title: r.title, body: r.body });
    return out;
  } catch (_) {
    return {};
  }
}

const BUILT_IN: Record<string, Record<string, { title: string; body: string }>> = {
  suhoor_wake: { en: { title: 'Time for suhoor 🌙', body: '{name} woke {group}' }, zh: { title: '该吃封斋饭了 🌙', body: '{name} 叫醒了{group}' } },
  eid: { en: { title: 'Eid Mubarak 🌙', body: 'From {name} · {group}' }, zh: { title: '开斋节快乐 🌙', body: '来自 {name} · {group}' } },
  // fasting together (0.260.0, supabase/group_fasts.sql): no time in the words, each phone has its own clock and zone
  together_ask: { en: { title: '{name} wants to fast together ✨', body: '{group} · Open to see the time and join.' }, zh: { title: '{name} 想一起断食 ✨', body: '{group} · 打开看看时间，一起加入。' } },
  together_plan: { en: { title: '{name} asks: {plan} together today ✨', body: '{group} · Open to join.' }, zh: { title: '{name} 发起：今天一起 {plan} ✨', body: '{group} · 打开加入。' } },
  // 拍一拍 (0.262.0, supabase/group_pats.sql): a friend's nudge, by hand; an invitation, never a reproach
  pat: { en: { title: '{name} nudged you 👋', body: 'Fast together tonight? · {group}' }, zh: { title: '{name} 拍了拍你 👋', body: '今晚一起断食吗？ · {group}' } },
  pat_ask: { en: { title: '{name} nudged you 👋', body: '{group} is fasting together today. Join in?' }, zh: { title: '{name} 拍了拍你 👋', body: '「{group}」今天要一起断食，来吗？' } },
};

/// A Ramadan notification's words for one phone: Tengbo's own when the row is there, else the built-in ones.
export function ramWords(key: string, lang: string, name: string, group: string, copy: Copy = {}, plan = '') {
  const l = lang === 'zh' ? 'zh' : 'en';
  const own = (copy[l] ?? []).filter((r) => r.title?.trim());
  const t = own[0] ?? BUILT_IN[key][l];
  const fill = (x: string) => x.replace(/\{(name|group|plan)\}/g, (_, k) => (k === 'name' ? name : k === 'plan' ? plan : group));
  return { title: fill(t.title), body: fill(t.body ?? '') };
}

type Phone = { token: string; lang: string };
// Sends one notification to each phone; forgets phones Firebase no longer knows. Returns how many arrived.
// deno-lint-ignore no-explicit-any
async function deliver(admin: any, phones: Phone[], make: (p: Phone) => Record<string, unknown>): Promise<number> {
  const token = await googleToken();
  let sent = 0;
  for (const p of phones) {
    const r = await fetch(`https://fcm.googleapis.com/v1/projects/${PROJECT}/messages:send`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ message: { token: p.token, ...make(p) } }),
    });
    if (r.ok) { sent++; continue; }
    const err = await r.text();
    if (r.status === 404 || err.includes('UNREGISTERED') || (r.status === 400 && err.includes('registration token'))) {
      await admin.from('push_tokens').delete().eq('token', p.token);
    } else {
      console.error('fcm', r.status, err.slice(0, 500));
    }
  }
  return sent;
}

// The group's other members' phones that want [col] ('suhoor' or 'cheers'), and the sender's name and the group's name.
// deno-lint-ignore no-explicit-any
async function groupPhones(admin: any, from: string, gid: string, col: string) {
  const { data: members } = await admin.from('group_members').select('user_id').eq('group_id', gid);
  const ids = ((members ?? []) as { user_id: string }[]).map((m) => m.user_id);
  if (!ids.includes(from)) return null;
  const others = ids.filter((u) => u !== from);
  const { data: phones } = others.length ? await admin.from('push_tokens').select('token, lang').in('user_id', others).eq(col, true) : { data: [] };
  const [{ data: prof }, { data: group }] = await Promise.all([
    admin.from('profiles').select('display_name').eq('user_id', from).maybeSingle(),
    admin.from('groups').select('name').eq('id', gid).maybeSingle(),
  ]);
  return { phones: (phones ?? []) as Phone[], name: (prof?.display_name ?? '') as string, gname: (group?.name ?? '') as string };
}

// ---------- the suhoor wake-up: one per group and night ----------
// deno-lint-ignore no-explicit-any
async function wake(admin: any, from: string, gid: string, night: string): Promise<Record<string, unknown>> {
  const g = await groupPhones(admin, from, gid, 'suhoor');
  if (!g) return { status: 'not_member' };
  if (!g.name) return { status: 'no_name' };
  const { error: dup } = await admin.from('suhoor_wakes').insert({ group_id: gid, night, from_user: from });
  if (dup) {
    if (dup.code !== '23505') return { status: 'not_ready' }; // the table isn't there yet (ramadan_push.sql not run)
    const { data: w } = await admin.from('suhoor_wakes').select('from_user').eq('group_id', gid).eq('night', night).maybeSingle();
    const { data: p } = w ? await admin.from('profiles').select('display_name').eq('user_id', w.from_user).maybeSingle() : { data: null };
    return { status: 'already', by: w?.from_user === from ? 'me' : (p?.display_name ?? '') };
  }
  if (!g.phones.length) return { status: 'sent', n: 0 };
  const copy = await keyCopy(admin, 'suhoor_wake');
  // the reminder sound (a ceramic bowl and a water drop, docs/sounds.md) on its own Android channel 'suhoor'
  const n = await deliver(admin, g.phones, (p) => ({
    notification: ramWords('suhoor_wake', p.lang, g.name, g.gname, copy),
    data: { kind: 'suhoor', gid },
    android: { priority: 'high', notification: { channel_id: 'suhoor', icon: 'ic_cheer', color: '#FFD60A', tag: `suhoor-${gid}` } },
    apns: { headers: { 'apns-collapse-id': `suhoor-${gid}`.slice(0, 64), 'apns-priority': '10' }, payload: { aps: { sound: 'bm_checkin2.wav', 'thread-id': gid, 'interruption-level': 'time-sensitive' } } },
  }));
  return { status: 'sent', n };
}

// ---------- Eid Mubarak to a group: once per sender, group and day ----------
// deno-lint-ignore no-explicit-any
async function eid(admin: any, from: string, gid: string, day: string): Promise<Record<string, unknown>> {
  const g = await groupPhones(admin, from, gid, 'cheers');
  if (!g) return { status: 'not_member' };
  if (!g.name) return { status: 'no_name' };
  const { error: dup } = await admin.from('eid_pushes').insert({ group_id: gid, from_user: from, day });
  if (dup) return { status: dup.code === '23505' ? 'already' : 'not_ready' };
  if (!g.phones.length) return { status: 'sent', n: 0 };
  const copy = await keyCopy(admin, 'eid');
  const n = await deliver(admin, g.phones, (p) => ({
    notification: ramWords('eid', p.lang, g.name, g.gname, copy),
    data: { kind: 'eid', gid },
    android: { notification: { channel_id: 'cheers2', icon: 'ic_cheer', color: '#FFD60A', tag: `eid-${gid}-${from}` } },
    apns: { headers: { 'apns-collapse-id': `eid-${gid}-${from}`.slice(0, 64) }, payload: { aps: { sound: 'bm_cheer2.wav', 'thread-id': gid } } },
  }));
  return { status: 'sent', n };
}

// ---------- fasting together: one notification per ask ----------
// deno-lint-ignore no-explicit-any
async function together(admin: any, from: string, gid: string, id: string): Promise<Record<string, unknown>> {
  const g = await groupPhones(admin, from, gid, 'cheers');
  if (!g) return { status: 'not_member' };
  if (!g.name) return { status: 'no_name' };
  // only the asker's own ask, of this group, made in the last ten minutes
  const { data: f, error } = await admin.from('group_fasts').select('kind, goal_hours, from_user, group_id, created_at').eq('id', id).maybeSingle();
  if (error) return { status: 'not_ready' }; // the table isn't there yet (group_fasts.sql not run)
  if (!f || f.from_user !== from || f.group_id !== gid || Date.now() - Date.parse(f.created_at) > 10 * 60 * 1000) return { status: 'gone' };
  const { error: dup } = await admin.from('group_fast_pushes').insert({ fast_id: id });
  if (dup) return { status: dup.code === '23505' ? 'already' : 'not_ready' };
  if (!g.phones.length) return { status: 'sent', n: 0 };
  const key = f.kind === 'plan' ? 'together_plan' : 'together_ask', h = Math.round(Number(f.goal_hours ?? 16));
  const copy = await keyCopy(admin, key);
  const n = await deliver(admin, g.phones, (p) => ({
    notification: ramWords(key, p.lang, g.name, g.gname, copy, `${h}:${24 - h}`),
    data: { kind: 'together', gid },
    android: { notification: { channel_id: 'cheers2', icon: 'ic_cheer', color: '#FFD60A', tag: `together-${gid}` } },
    apns: { headers: { 'apns-collapse-id': `together-${gid}`.slice(0, 64) }, payload: { aps: { sound: 'bm_cheer2.wav', 'thread-id': gid } } },
  }));
  return { status: 'sent', n };
}

// ---------- 拍一拍: one notification per nudge ----------
// deno-lint-ignore no-explicit-any
async function pat(admin: any, from: string, gid: string, to: string): Promise<Record<string, unknown>> {
  // the sender's own fresh nudge of this friend in this group, not yet sent (pat_friend made it and checked the rules)
  const { data: rows, error } = await admin.from('group_pats').select('day, created_at, pushed').eq('group_id', gid).eq('from_user', from).eq('to_user', to).order('created_at', { ascending: false }).limit(1);
  if (error) return { status: 'not_ready' }; // the table isn't there yet (group_pats.sql not run)
  const row = rows?.[0];
  if (!row || Date.now() - Date.parse(row.created_at) > 10 * 60 * 1000) return { status: 'gone' };
  if (row.pushed) return { status: 'already' };
  const { data: members } = await admin.from('group_members').select('user_id').eq('group_id', gid).in('user_id', [from, to]);
  if ((members?.length ?? 0) < 2) return { status: 'not_member' };
  const { data: off } = await admin.from('pat_off').select('user_id').eq('user_id', to).maybeSingle();
  if (off) return { status: 'off' };
  const { data: marked } = await admin.from('group_pats').update({ pushed: true }).eq('from_user', from).eq('to_user', to).eq('day', row.day).eq('pushed', false).select('day');
  if (!marked?.length) return { status: 'already' };
  const [{ data: phones }, { data: prof }, { data: group }, { data: asks }] = await Promise.all([
    admin.from('push_tokens').select('token, lang').eq('user_id', to).eq('cheers', true),
    admin.from('profiles').select('display_name').eq('user_id', from).maybeSingle(),
    admin.from('groups').select('name').eq('id', gid).maybeSingle(),
    admin.from('group_fasts').select('id').eq('group_id', gid).eq('day', row.day).limit(1),
  ]);
  if (!prof?.display_name) return { status: 'no_name' };
  if (!phones?.length) return { status: 'sent', n: 0 };
  const key = asks?.length ? 'pat_ask' : 'pat';
  const copy = await keyCopy(admin, key);
  const n = await deliver(admin, phones as Phone[], (p) => ({
    notification: ramWords(key, p.lang, prof.display_name, group?.name ?? '', copy),
    data: { kind: 'pat', gid },
    android: { notification: { channel_id: 'cheers2', icon: 'ic_cheer', color: '#FFD60A', tag: `pat-${gid}-${from}` } },
    apns: { headers: { 'apns-collapse-id': `pat-${gid}-${from}`.slice(0, 64) }, payload: { aps: { sound: 'bm_cheer2.wav', 'thread-id': gid } } },
  }));
  return { status: 'sent', n };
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

  let b: { kind?: string; gid?: string; to?: string; day?: string; night?: string; id?: string };
  try {
    b = await req.json();
  } catch {
    return reply(400, { error: 'body' });
  }
  const { kind = 'cheer', gid = '', to = '', day = '', night = '', id = '' } = b;
  const ymd = /^\d{4}-\d{2}-\d{2}$/;
  // 拍一拍: one notification to the friend
  if (kind === 'pat') {
    if (!uuid.test(gid) || !uuid.test(to)) return reply(400, { error: 'bad' });
    try {
      const r = await pat(admin, data.user.id, gid, to);
      console.log('cheer-push', kind, JSON.stringify(r));
      return reply(200, r);
    } catch (e) {
      console.error('cheer-push', kind, String(e));
      return reply(500, { status: 'error' });
    }
  }
  // fasting together: one notification to the group for a fresh ask
  if (kind === 'together') {
    if (!uuid.test(gid) || !uuid.test(id)) return reply(400, { error: 'bad' });
    try {
      const r = await together(admin, data.user.id, gid, id);
      console.log('cheer-push', kind, JSON.stringify(r));
      return reply(200, r);
    } catch (e) {
      console.error('cheer-push', kind, String(e));
      return reply(500, { status: 'error' });
    }
  }
  // Ramadan's group notifications answer with what happened (sent, already, not_ready, ...)
  if (kind === 'suhoor' || kind === 'eid') {
    const d = kind === 'suhoor' ? night : day;
    if (!uuid.test(gid) || !ymd.test(d)) return reply(400, { error: 'bad' });
    try {
      const r = kind === 'suhoor' ? await wake(admin, data.user.id, gid, d) : await eid(admin, data.user.id, gid, d);
      console.log('cheer-push', kind, JSON.stringify(r));
      return reply(200, r);
    } catch (e) {
      console.error('cheer-push', kind, String(e));
      return reply(500, { status: 'error' });
    }
  }
  if (kind !== 'cheer') return reply(400, { error: 'bad' });
  if (!uuid.test(gid) || !uuid.test(to) || !/^\d{4}-\d{2}-\d{2}$/.test(day) || to === data.user.id) return reply(400, { error: 'bad' });

  // answer at once; the notification waits for the Undo window in the background
  const job = send(admin, data.user.id, gid, to, day).then((r) => console.log('cheer-push', r)).catch((e) => console.error('cheer-push', String(e)));
  // deno-lint-ignore no-explicit-any
  const rt = (globalThis as any).EdgeRuntime;
  if (rt?.waitUntil) rt.waitUntil(job);
  else await job;
  return reply(202, { ok: true });
});
