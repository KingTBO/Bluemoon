// The Slack post for one feedback message (Tengbo, 2026-12-09: "present in a template format like which version, which
// device, which language, is it feedback or bug ... and content"). Every post has the same card: a title with the type,
// then Type, App, Version, Device, Language and the message number, then the message itself as plain text, so nothing a
// person writes can become a link, a mention or formatting. Pure, so slack_test.ts can check it without Slack.
// Check: node supabase/functions/feedback/slack_test.ts

export type Feedback = { id?: number | string | null; kind: string; text: string; app: string; device: string; lang: string };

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
      { type: 'section', text: { type: 'mrkdwn', text: '*Message*' } },
      { type: 'section', text: { type: 'plain_text', text: f.text, emoji: false } },
      { type: 'divider' },
    ],
  };
}
