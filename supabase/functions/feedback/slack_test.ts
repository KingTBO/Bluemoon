// node supabase/functions/feedback/slack_test.ts  (Node 22.18+ runs TypeScript as is)
import assert from 'node:assert/strict';
import { esc, platform, slackCard } from './slack.ts';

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
console.log('slack card: all good');
