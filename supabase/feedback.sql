-- Bluemoon 0.182.0: Send feedback (Me > About > Send feedback), Tengbo 2026-12-09.
-- Paste all of this into Supabase > SQL Editor and press Run. It only ADDS one table; nothing is dropped and no existing
-- data is touched. Safe to run twice.
--
-- Read the messages: Supabase > Table Editor > feedback (newest at the bottom; sort by "at"). Tick "done" when handled.
-- Each row: the kind (bug, idea, other), the words, the app version, the phone model and system, the app's language.
-- Never the account, a name, an email, fasts, weight or health answers. Only the function "feedback" writes here (with
-- the service role); the app and anyone with the public key can neither read nor change it.
-- Kept 2 years, then deleted by the function itself (the privacy policy says so).

create table if not exists public.feedback (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  kind text not null check (kind in ('bug', 'idea', 'other')),
  text text not null check (char_length(text) between 3 and 1000),
  app text not null default '' check (char_length(app) <= 24),
  device text not null default '' check (char_length(device) <= 60),
  lang text not null default 'en' check (lang in ('en', 'zh')),
  done boolean not null default false
);
create index if not exists feedback_at on public.feedback (at);
alter table public.feedback enable row level security;
-- no policies on purpose: with RLS on and none given, the public key sees nothing and can write nothing
revoke all on public.feedback from anon, authenticated;
