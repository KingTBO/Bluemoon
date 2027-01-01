// Lightly: delete the signed-in person's account, for good.
// The app calls this with the person's own access token. The token is checked here, and only the account it belongs to
// can be deleted. The service role key is supplied by Supabase to this function at run time; it is never in the app or the repo.
// Deploy: supabase functions deploy delete-account --no-verify-jwt   (the token is verified below)
//
// Sign in with Apple (App Review 5.1.1(v), 0.251.1): when an Apple account is deleted, Apple's tokens for it must be
// revoked too. Apple's key for Sign in with Apple is set as four function secrets (never in the repo):
//   APPLE_TEAM_ID, APPLE_KEY_ID, APPLE_PRIVATE_KEY (the whole .p8 text), APPLE_CLIENT_ID (the app id, app.bluemoon.fasting)
// With them set, the iPhone's first call for an Apple account deletes nothing and answers { apple: true }; the app then
// shows Apple's sheet and calls again with a fresh authorization code, which is swapped for Apple's refresh token and
// revoked. The account is deleted either way: a failed revoke is logged, never a reason to keep someone's data.
import { createClient } from 'npm:@supabase/supabase-js@2';
import { importPKCS8, SignJWT } from 'npm:jose@5';

const apple = {
  team: Deno.env.get('APPLE_TEAM_ID') || '',
  kid: Deno.env.get('APPLE_KEY_ID') || '',
  p8: (Deno.env.get('APPLE_PRIVATE_KEY') || '').replace(/\\n/g, '\n'),
  client: Deno.env.get('APPLE_CLIENT_ID') || 'app.bluemoon.fasting',
};
const appleReady = () => !!(apple.team && apple.kid && apple.p8);

// Apple's client secret: a short-lived ES256 token signed with the Sign in with Apple key
async function appleSecret(): Promise<string> {
  const key = await importPKCS8(apple.p8, 'ES256');
  return await new SignJWT({})
    .setProtectedHeader({ alg: 'ES256', kid: apple.kid })
    .setIssuer(apple.team)
    .setIssuedAt()
    .setExpirationTime('5m')
    .setAudience('https://appleid.apple.com')
    .setSubject(apple.client)
    .sign(key);
}

// the authorization code -> Apple's refresh token -> revoked. Returns '' when done, else why not.
async function appleRevoke(code: string): Promise<string> {
  const secret = await appleSecret();
  const form = (o: Record<string, string>) => new URLSearchParams(o);
  const t = await fetch('https://appleid.apple.com/auth/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: form({ client_id: apple.client, client_secret: secret, code, grant_type: 'authorization_code' }),
  });
  const tj = await t.json().catch(() => ({}));
  const tok = tj.refresh_token || tj.access_token;
  if (!t.ok || !tok) return `token ${t.status} ${tj.error || ''}`;
  const r = await fetch('https://appleid.apple.com/auth/revoke', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: form({ client_id: apple.client, client_secret: secret, token: tok, token_type_hint: tj.refresh_token ? 'refresh_token' : 'access_token' }),
  });
  return r.ok ? '' : `revoke ${r.status}`;
}

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const reply = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
  if (req.method !== 'POST') return reply(405, { error: 'method' });

  const token = (req.headers.get('Authorization') || '').replace(/^Bearer\s+/i, '');
  if (!token) return reply(401, { error: 'signed out' });

  const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  // who is asking: the account the token belongs to, and no other
  const { data, error } = await admin.auth.getUser(token);
  if (error || !data?.user) return reply(401, { error: 'signed out' });
  const uid = data.user.id;

  // an Apple account on an iPhone: Apple's code first (see the top of this file)
  const body = await req.json().catch(() => ({}));
  const isApple = (data.user.identities || []).some((i) => i.provider === 'apple') ||
    ((data.user.app_metadata?.providers as string[] | undefined) || []).includes('apple');
  if (isApple && body?.ios === true && appleReady()) {
    const code = typeof body.apple_code === 'string' ? body.apple_code : '';
    if (!code || code.length > 2048) return reply(200, { apple: true });
    const why = await appleRevoke(code).catch((e) => `error ${e}`);
    if (why) console.error('apple revoke failed:', why);
  }

  // the backup (it also holds the profile picture), then the account itself
  const del = await admin.from('lightly_state').delete().eq('user_id', uid);
  if (del.error) return reply(500, { error: 'backup' });
  const gone = await admin.auth.admin.deleteUser(uid);
  if (gone.error) return reply(500, { error: 'account' });

  return reply(200, { ok: true });
});
