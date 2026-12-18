// node supabase/functions/feedback/slack_test.ts  (Node 22.18+ runs TypeScript as is)
import assert from 'node:assert/strict';
import { EMAIL, esc, mailto, platform, slackCard } from './slack.ts';

const c = slackCard({ id: 42, kind: 'bug', text: 'The wheel skips a minute <@U123> <https://x.io|click> *bold*', app: '0.182.0', device: 'iPhone17,1 · iOS 26.1', lang: 'en' });
assert.equal(c.blocks[0].text.text, '🐞 Bug report');
const fields = (c.blocks[1] as any).fields.map((f: any) => f.text);
assert.deepEqual(fields, ['*Type*\nBug', '*App*\nBluemoon · iPhone', '*Version*\nv0.182.0', '*Device*\niPhone17,1 · iOS 26.1', '*Language*\nEnglish', '*No.*\n#42']);
// the message is plain text: no mention, link or bold can come from it
assert.equal((c.blocks[3] as any).text.type, 'plain_text');
assert.equal((c.blocks[3] as any).text.text, 'The wheel skips a minute <@U123> <https://x.io|click> *bold*');
assert.ok(!c.text.includes('<@'), 'the notification line is escaped');
assert.equal(esc('<a&b>'), '&lt;a&amp;b&gt;');

const z = slackCard({ id: null, kind: 'idea', text: '希望加一个锁屏小组件', app: '0.182.0', device: 'Google Pixel 9 · Android 16', lang: 'zh' });
assert.equal(z.blocks[0].text.text, '💡 Idea');
assert.ok((z.blocks[1] as any).fields.some((f: any) => f.text === '*Language*\n中文'));
assert.ok((z.blocks[1] as any).fields.some((f: any) => f.text === '*App*\nBluemoon · Android'));
assert.ok((z.blocks[1] as any).fields.some((f: any) => f.text === '*No.*\n?'));

assert.equal(slackCard({ kind: 'other', text: 'hi there', app: '', device: '<!channel>', lang: 'en' }).blocks[0].text.text, '💬 Other feedback');
assert.ok((slackCard({ kind: 'other', text: 'hi', app: '', device: '<!channel>', lang: 'en' }).blocks[1] as any).fields.some((f: any) => f.text === '*Device*\n&lt;!channel&gt;'));
assert.equal(platform('web'), 'Web');
// 0.192.0: "You can reply to me" adds Reply to with a mail link; every card ends with Open in Supabase and the ✅ line
const open = 'https://supabase.com/dashboard/project/abc/editor/20393?schema=public&filter=id%3Aeq%3A7';
const r = slackCard({ id: 7, kind: 'bug', text: 'Crash on start', app: '0.192.0', device: 'iPhone17,1 · iOS 26.1', lang: 'en', reply: 'maya@example.com', open });
assert.equal((r.blocks[2] as any).text.text, '*Reply to*\n<mailto:maya@example.com?subject=Re%3A%20your%20Bluemoon%20feedback%20%237|maya@example.com>');
const ctx = (r.blocks.find((b: any) => b.type === 'context') as any).elements[0].text;
assert.ok(ctx.includes(`<${open}|Open in Supabase>`));
assert.ok(ctx.includes('React with ✅ once it is handled.'));
assert.ok(ctx.includes('Reply by email'));
assert.equal(mailto('a@b.cn', 3, 'zh'), 'mailto:a@b.cn?subject=' + encodeURIComponent('回复：你的 Bluemoon 意见反馈 #3'));
// no reply asked: no Reply to row, the context says so
const n = slackCard({ id: 8, kind: 'idea', text: 'More moons', app: '0.192.0', device: 'Pixel', lang: 'en', reply: '', open });
assert.ok(!n.blocks.some((b: any) => b.text?.text?.startsWith('*Reply to*')));
assert.ok((n.blocks.find((b: any) => b.type === 'context') as any).elements[0].text.startsWith('No reply asked for.'));
// anything that is not a plain email never becomes a link
for (const bad of ['a@b.com|<!channel>', '<@U1>@x.com', 'a@b', 'a b@c.com', 'x@y.com>evil', ''])
  assert.ok(!EMAIL.test(bad), bad);
const b = slackCard({ id: 9, kind: 'other', text: 'hi there', app: '', device: '', lang: 'en', reply: 'a@b.com|<!channel>', open: 'javascript:alert(1)' });
assert.ok(!JSON.stringify(b).includes('<!channel>'));
assert.ok(!JSON.stringify(b).includes('javascript:'));
for (const ok of ['maya@example.com', "o'brien+fb@mail.co.uk", 'a.b-c@qq.com']) assert.ok(EMAIL.test(ok), ok);
console.log('slack card: all good');
