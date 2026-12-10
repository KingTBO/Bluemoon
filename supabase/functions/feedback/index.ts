// Bluemoon 0.182.0: Send feedback (Me > About), Tengbo 2026-12-09 ("Form in Me, saved in our database").
// The app posts { kind, text, app, device, lang } (mobile/lib/core/feedback.dart) with the public key and no account:
// it works signed out and names nobody. This keeps the message in the table feedback (supabase/feedback.sql) and posts it
// to the team's Slack channel (#feedback-bluemoon) as one fixed card (slack.ts) when the secret SLACK_FEEDBACK_WEBHOOK is set (a Slack "incoming webhook" address; set it
// under Edge Functions > Secrets, never in the repo or a chat). No webhook: the message is still kept.
// 0.192.0: an optional { reply } (an email) when the person turned on "You can reply to me"; kept in the column reply
// (supabase/feedback_reply.sql) and shown on the Slack card as a mail link. Anything that is not a plain email is dropped.
// FEEDBACK_TABLE_ID (optional secret): the table's id in Supabase's Table Editor, for the card's "Open in Supabase" link.
// Deploy: supabase functions deploy feedback --no-verify-jwt   (the app's public key is not a JWT; the checks are below)
import { createClient } from 'npm:@supabase/supabase-js@2';
import { EMAIL, slackCard } from './slack.ts';

const KINDS = ['bug', 'idea', 'other'];
const HOURLY = 300; // more than this many messages in an hour from everyone together and the rest wait (a flood, not people)

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const reply = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
const str = (v: unknown, max: number) => (typeof v === 'string' ? v.replace(/\u0000/g, '').trim().slice(0, max) : '');

// The message in Supabase's Table Editor, filtered to its row (the project ref comes from SUPABASE_URL).
function openLink(id: unknown): string {
  const ref = (Deno.env.get('SUPABASE_URL') ?? '').match(/^https:\/\/([a-z0-9]+)\.supabase\.co/)?.[1];
  if (!ref) return '';
  const table = Deno.env.get('FEEDBACK_TABLE_ID') ?? '20393';
  const filter = id == null ? '' : `&filter=id%3Aeq%3A${encodeURIComponent(String(id))}`;
  return `https://supabase.com/dashboard/project/${ref}/editor/${table}?schema=public${filter}`;
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
  if (req.method !== 'POST') return reply(405, { error: 'method' });
  let b: Record<string, unknown>;
  try {
    const raw = await req.text();
    if (raw.length > 8000) return reply(413, { error: 'too big' });
    b = JSON.parse(raw);
  } catch {
    return reply(400, { error: 'json' });
  }
  const kind = typeof b.kind === 'string' && KINDS.includes(b.kind) ? b.kind : '';
  const text = str(b.text, 1000);
  const app = /^[0-9A-Za-z.+-]{1,24}$/.test(String(b.app ?? '')) ? String(b.app) : '';
  const device = str(b.device, 60);
  const lang = b.lang === 'zh' ? 'zh' : 'en';
  const to = str(b.reply, 80);
  const replyTo = EMAIL.test(to) ? to : '';
  if (!kind || text.length < 3) return reply(400, { error: 'feedback' });

  const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const since = new Date(Date.now() - 3600_000).toISOString();
  const { count } = await admin.from('feedback').select('id', { count: 'exact', head: true }).gt('at', since);
  if ((count ?? 0) >= HOURLY) return reply(429, { error: 'too many' });

  const base = { kind, text, app, device, lang };
  let { data: row, error } = await admin.from('feedback').insert(replyTo ? { ...base, reply: replyTo } : base).select('id').single();
  // before feedback_reply.sql has run there is no column reply: keep the message anyway (the card still shows the email)
  if (error && replyTo) ({ data: row, error } = await admin.from('feedback').insert(base).select('id').single());
  if (error) return reply(500, { error: 'save' });

  // keep 2 years, no longer (a cheap delete; most days it finds nothing)
  await admin.from('feedback').delete().lt('at', new Date(Date.now() - 730 * 86400_000).toISOString());

  const hook = Deno.env.get('SLACK_FEEDBACK_WEBHOOK');
  if (hook) {
    // the same card every time (slack.ts): type, app, version, device, language, number, then the words as plain text
    try {
      await fetch(hook, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(slackCard({ id: row?.id, kind, text, app, device, lang, reply: replyTo, open: openLink(row?.id) })),
      });
    } catch {
      // the message is saved; Slack missing one is fine
    }
  }
  return reply(200, { ok: true });
});
