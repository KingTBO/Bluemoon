// The Slack post for one feedback message (Tengbo, 2026-12-09: "present in a template format like which version, which
// device, which language, is it feedback or bug ... and content"). Every post has the same card: a title with the type,
// then Type, App, Version, Device, Language and the message number, then the message itself as plain text, so nothing a
// person writes can become a link, a mention or formatting. Pure, so slack_test.ts can check it without Slack.
// 0.192.0 (Tengbo, 2026-12-10, picked "Optional email, off by default"): when the person turned on "You can reply to me",
// the card adds "Reply to" with their email as a mail link (subject "Re: your Bluemoon feedback #N"), and every card ends
// with a link that opens the message in Supabase and "React with ✅ once it is handled." Links, not buttons: a button
// from a webhook app with no interactivity shows Slack's warning sign after each click.
// Check: node supabase/functions/feedback/slack_test.ts

export type Feedback = {
  id?: number | string | null; kind: string; text: string; app: string; device: string; lang: string;
  reply?: string; open?: string;
};

/** An email the card may link to: plain letters only, so nothing in it can break out of Slack's <mailto:...|...> link. */
export const EMAIL = /^[A-Za-z0-9._%+'-]{1,64}@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}$/;

/** The mail link on the card: the reply opens with the subject filled in, in the language the person wrote in. */
export function mailto(to: string, id: number | string | null | undefined, lang: string): string {
  const n = id == null ? '' : ` #${id}`;
  const subject = lang === 'zh' ? `回复：你的 Bluemoon 意见反馈${n}` : `Re: your Bluemoon feedback${n}`;
  return `mailto:${to}?subject=${encodeURIComponent(subject)}`;
}

const TITLE: Record<string, string> = { bug: '🐞 Bug report', idea: '💡 Idea', other: '💬 Other feedback' };
const TYPE: Record<string, string> = { bug: 'Bug', idea: 'Idea', other: 'Other' };

/** Slack's three special characters; with these escaped, mrkdwn can't make links or mentions from what someone typed. */
export const esc = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

/** iPhone or Android, from the device line the app sends ("iPhone17,1 · iOS 26.1", "Google Pixel 9 · Android 16"). */
export function platform(device: string): string {
  if (/\biOS\b|iPhone|iPad/.test(device)) return 'iPhone';
  if (/Android/.test(device)) return 'Android';
  return device === 'web' ? 'Web' : '?';
}

export function slackCard(f: Feedback) {
  const title = TITLE[f.kind] ?? TITLE.other;
  const lang = f.lang === 'zh' ? '中文' : 'English';
  const field = (k: string, v: string) => ({ type: 'mrkdwn', text: `*${k}*\n${esc(v || '?')}` });
  return {
    // the line Slack shows in notifications and on the lock screen
    text: `${title} · v${f.app || '?'} · ${f.device || '?'} · ${lang}: ${esc(f.text).slice(0, 120)}`,
    unfurl_links: false,
    unfurl_media: false,
    blocks: [
      { type: 'header', text: { type: 'plain_text', text: title, emoji: true } },
      {
        type: 'section',
        fields: [
          field('Type', TYPE[f.kind] ?? 'Other'),
          field('App', `Bluemoon · ${platform(f.device)}`),
          field('Version', f.app ? `v${f.app}` : ''),
          field('Device', f.device),
          field('Language', lang),
          field('No.', f.id == null ? '' : `#${f.id}`),
        ],
      },
      ...(f.reply && EMAIL.test(f.reply)
        ? [{ type: 'section', text: { type: 'mrkdwn', text: `*Reply to*\n<${mailto(f.reply, f.id, f.lang)}|${f.reply}>` } }]
        : []),
      { type: 'section', text: { type: 'mrkdwn', text: '*Message*' } },
      { type: 'section', text: { type: 'plain_text', text: f.text, emoji: false } },
      {
        type: 'context',
        elements: [{
          type: 'mrkdwn',
          text: [
            f.reply && EMAIL.test(f.reply) ? 'Reply by email: tap the address above.' : 'No reply asked for.',
            f.open && /^https:\/\/[^\s<>|]+$/.test(f.open) ? `<${f.open}|Open in Supabase>` : '',
            'React with ✅ once it is handled.',
          ].filter(Boolean).join('  ·  '),
        }],
      },
      { type: 'divider' },
    ],
  };
}
