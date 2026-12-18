-- Bluemoon 0.192.0: "You can reply to me" in Send feedback (Tengbo, 2026-12-10, picked "Optional email, off by default").
-- Paste all of this into Supabase > SQL Editor and press Run. It only ADDS one empty column to the table feedback
-- (made by feedback.sql); nothing is dropped and no existing message changes. Safe to run twice.
--
-- reply: the email the person typed when they turned on "You can reply to me" (off every time the form opens). Empty for
-- everyone else, so feedback stays anonymous unless the person asks for an answer. Used only to answer that message;
-- deleted with the message after 2 years. The Slack card shows it as a mail link; answer from support@bluemoonfast.com.
alter table public.feedback add column if not exists reply text check (reply is null or char_length(reply) <= 80);
