# Send feedback (0.182.0)

Tengbo picked "Form in Me, saved in our database" (2026-12-09). A row at the top of Me > About, "Send feedback" (意见反馈), opens a short form: Bug, Idea or Other, and a few lines of text.

## What one message carries

The type, the words (3 to 1000 characters), the app version, the phone model and system ("iPhone17,1 · iOS 26.1"), and the app's language. Nothing else: never fasts, weight, health answers, the city, the account or a phone number. It works signed out and is not tied to the account. Shape and limits: `mobile/lib/core/feedback.dart`; the form: `mobile/lib/screens/feedback_sheet.dart`; tests: `mobile/test/feedback_test.dart`.

## Where it goes

- **Bluemoon:** the edge function `feedback` (`supabase/functions/feedback/index.ts`) checks the message, keeps it in the table `feedback` (`supabase/feedback.sql`, readable only with the service role, kept two years) and posts it to Slack.
- **轻伴:** the China server's helper (`/feedback`), table `stats.feedback`, never leaves China. See `docs/china-server.md`.

## The Slack card (#feedback-bluemoon)

Tengbo, 2026-12-09: "present in a template format like which version, which device, which language, is it feedback or bug ... and content". Every Bluemoon message is the same card (`supabase/functions/feedback/slack.ts`, checked by `node supabase/functions/feedback/slack_test.ts`):

- a title with the type: 🐞 Bug report, 💡 Idea or 💬 Other feedback
- Type, App (Bluemoon · iPhone or Android), Version, Device, Language, No. (the row's id in the table)
- Message, as plain text, so nothing a person types can ping a channel, mention someone or post a link

轻伴 posts one card a day with only the count of each type.

## Setup (Tengbo, once)

1. Slack: https://api.slack.com/apps > Create New App > From scratch, name "Bluemoon feedback". Incoming Webhooks > on > Add New Webhook > #feedback-bluemoon. Copy the address.
2. Supabase (Bluemoon project) > Edge Functions > Secrets: add `SLACK_FEEDBACK_WEBHOOK` with that address. Never in a chat, an issue or the repository.
3. Supabase > SQL Editor: run `supabase/feedback.sql`.
4. Deploy the function: `supabase functions deploy feedback --no-verify-jwt` (the app's public key is not a JWT; the function does its own checks and allows at most 300 messages an hour from everyone together).
5. China server, after the merge: re-run `install.sh`, then `bash install.sh slack` with the same webhook address.

Without the webhook the messages are still kept; read them in the Table Editor (table `feedback`, newest first). Tick `done` when one is handled.

## Rules

- Never add fasts, weight, health answers, place or the account to a message. Change the privacy page with any change to what a message carries.
- No popup asks for feedback, ever: the row in Me is the only way in.
