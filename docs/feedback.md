# Send feedback (0.182.0, reply in 0.192.0)

Tengbo picked "Form in Me, saved in our database" (2026-12-09). A row at the top of Me > About, "Send feedback" (意见反馈), opens a short form: Bug, Idea or Other, and a few lines of text.

## What one message carries

The type, the words (3 to 1000 characters), the app version, the phone model and system ("iPhone17,1 · iOS 26.1"), and the app's language. Nothing else: never fasts, weight, health answers, the city, the account or a phone number. It works signed out and is not tied to the account. One exception the person chooses (next section). Shape and limits: `mobile/lib/core/feedback.dart`; the form: `mobile/lib/screens/feedback_sheet.dart`; tests: `mobile/test/feedback_test.dart`.

## You can reply to me (0.192.0)

Tengbo, 2026-12-10, asked for "a link to the ticket, so we know how we can reply and where" and picked "Optional email, off by default". Under the words a switch, "You can reply to me" (可以回复我), is off every time the form opens. Off, the message stays anonymous as before. On, a field asks for an email, filled in with the signed-in account's email (never Apple's hidden `@privaterelay.appleid.com` address, which only takes mail from domains registered with Apple), and Send waits for a real address. The note under it says the email is used only to answer.

- **Bluemoon:** email only. Stored in the column `reply` (`supabase/feedback_reply.sql`), deleted with the message after two years. Answer from support@bluemoonfast.com.
- **轻伴:** "可以联系我", an email or a WeChat ID (微信号, a letter then 6 to 20 letters, digits, `_` or `-`), kept in `stats.feedback.reply` on the China server; `bash install.sh feedback` lists it beside each message, and the daily Slack count adds how many asked for a reply. It never leaves China.

The same email rule is in `mobile/lib/core/feedback.dart`, `slack.ts` (`EMAIL`) and the China helper (`REPLY`); anything else is dropped by the server.

## Where it goes

- **Bluemoon:** the edge function `feedback` (`supabase/functions/feedback/index.ts`) checks the message, keeps it in the table `feedback` (`supabase/feedback.sql`, readable only with the service role, kept two years) and posts it to Slack.
- **轻伴:** the China server's helper (`/feedback`), table `stats.feedback`, never leaves China. Since 0.192.1 each message also arrives at once as a card in the team's 飞书 (Feishu, run in mainland China) group through a custom bot with 签名校验 (`bash install.sh feishu`; Tengbo, 2026-12-10: "auto update … better to be free"). See `docs/china-server.md`.

## The Slack card (#feedback-bluemoon)

Tengbo, 2026-12-09: "present in a template format like which version, which device, which language, is it feedback or bug ... and content". Every Bluemoon message is the same card (`supabase/functions/feedback/slack.ts`, checked by `node supabase/functions/feedback/slack_test.ts`):

- a title with the type: 🐞 Bug report, 💡 Idea or 💬 Other feedback
- Type, App (Bluemoon · iPhone or Android), Version, Device, Language, No. (the row's id in the table)
- Reply to (only when the person asked for an answer): their email as a mail link; tapping it opens a new email with the subject "Re: your Bluemoon feedback #N" (中文: 回复：你的 Bluemoon 意见反馈 #N)
- Message, as plain text, so nothing a person types can ping a channel, mention someone or post a link
- a last line: "Reply by email: tap the address above." or "No reply asked for.", then "Open in Supabase" (the message's row in the Table Editor) and "React with ✅ once it is handled."

These are links, not buttons: a button from a webhook app with no interactivity set up shows Slack's warning sign after every click. The table's Table Editor id is 20393; if the table is ever made again, set the secret `FEEDBACK_TABLE_ID` to the new one.

轻伴 posts one card a day with only the count of each type; the words go to 飞书 instead (above).

## Setup (Tengbo, once)

1. Slack: https://api.slack.com/apps > Create New App > From scratch, name "Bluemoon feedback". Incoming Webhooks > on > Add New Webhook > #feedback-bluemoon. Copy the address.
2. Supabase (Bluemoon project) > Edge Functions > Secrets: add `SLACK_FEEDBACK_WEBHOOK` with that address. Never in a chat, an issue or the repository.
3. Supabase > SQL Editor: run `supabase/feedback.sql`.
4. Deploy the function: `supabase functions deploy feedback --no-verify-jwt` (the app's public key is not a JWT; the function does its own checks and allows at most 300 messages an hour from everyone together).
5. China server, after the merge: re-run `install.sh`, then `bash install.sh slack` with the same webhook address.
6. For "You can reply to me" (0.192.0): run `supabase/feedback_reply.sql`, deploy the function again, and re-run `install.sh` on the China server.

Without the webhook the messages are still kept; read them in the Table Editor (table `feedback`, newest first). Tick `done` when one is handled.

## Rules

- Never add fasts, weight, health answers, place or the account to a message. Change the privacy page with any change to what a message carries.
- No popup asks for feedback, ever: the row in Me is the only way in.
