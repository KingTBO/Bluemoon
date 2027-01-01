// Send feedback (0.182.0, Tengbo picked "Form in Me, saved in our database", 2026-12-09): what one message carries.
// Kept pure so the server's checks (supabase/functions/feedback, and the China server's helper /feedback) and the app
// agree on one shape. A message carries its kind, the words the person wrote, the app version, the phone model and
// system, and the app's language. Never fasts, weight, health answers, the city, the account or the phone number.

/// The three kinds, in the order the form shows them (Bug, Idea, Other).
const feedbackKinds = ['bug', 'idea', 'other'];

/// The most a message may hold, in characters (the form stops there too).
const feedbackMax = 1000;

/// Fewer than this many characters and Send stays off.
const feedbackMin = 3;

/// Can these words be sent? Spaces at the ends don't count.
bool feedbackOk(String text) => text.trim().length >= feedbackMin;

/// Where the team may answer (0.192.0, Tengbo picked "Optional email, off by default", 2026-12-10): only when the person
/// turns on "You can reply to me". Bluemoon takes an email address; 轻伴 takes an email or a WeChat ID (微信号), as
/// mainland users rarely read email. Kept with the message, never anywhere else.
const feedbackReplyMax = 80;

// the same rule as EMAIL in supabase/functions/feedback/slack.ts (and the China helper), so what the app takes the server keeps
final _email = RegExp(r"^[A-Za-z0-9._%+'-]{1,64}@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}$");
final _wechat = RegExp(r'^[a-zA-Z][-_a-zA-Z0-9]{5,19}$');

/// Is this a reply address the team can use? Bluemoon: an email. 轻伴 ([china]): an email or a WeChat ID.
bool feedbackReplyOk(String to, {bool china = false}) {
  final t = to.trim();
  if (t.isEmpty || t.length > feedbackReplyMax) return false;
  return _email.hasMatch(t) || (china && _wechat.hasMatch(t));
}

/// The body sent to `/functions/v1/feedback`. [device] is the phone model and system ("iPhone17,1 · iOS 26.1"), cut short;
/// [lang] is the app's language, 'en' or 'zh'; [reply] the address the person chose to be answered at, if any.
Map<String, String> feedbackBody({required int kind, required String text, required String app, required String device, required bool zh, String reply = ''}) {
  final t = text.trim();
  final d = device.trim();
  return {
    'kind': feedbackKinds[kind.clamp(0, feedbackKinds.length - 1)],
    'text': t.length > feedbackMax ? t.substring(0, feedbackMax) : t,
    'app': app,
    'device': d.length > 60 ? d.substring(0, 60) : d,
    'lang': zh ? 'zh' : 'en',
    if (reply.trim().isNotEmpty) 'reply': reply.trim(),
  };
}
