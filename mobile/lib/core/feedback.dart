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

/// The body sent to `/functions/v1/feedback`. [device] is the phone model and system ("iPhone17,1 · iOS 26.1"), cut short;
/// [lang] is the app's language, 'en' or 'zh'.
Map<String, String> feedbackBody({required int kind, required String text, required String app, required String device, required bool zh}) {
  final t = text.trim();
  final d = device.trim();
  return {
    'kind': feedbackKinds[kind.clamp(0, feedbackKinds.length - 1)],
    'text': t.length > feedbackMax ? t.substring(0, feedbackMax) : t,
    'app': app,
    'device': d.length > 60 ? d.substring(0, 60) : d,
    'lang': zh ? 'zh' : 'en',
  };
}
