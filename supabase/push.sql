-- Bluemoon 0.148.0: Cheer notifications ("Maya is cheering for you ✨"), Tengbo, 2026-12-04.
-- Paste all of this into Supabase > SQL Editor and press Run. It only ADDS two tables and two functions; nothing is
-- dropped and no existing data is touched. Safe to run twice. The app works without it (no notifications) until it runs.
--
-- push_tokens: the phones that may get a notification, one row per phone (Firebase's token for that install), with the
-- language the notification is written in. Only the person's own phones; written only through the two functions below
-- and read only by the cheer-push Edge Function (service role). Deleting the account deletes the rows.
-- cheer_pushes: which cheers already sent a notification, so Cheer, Undo, Cheer again never sends a second one.

create table if not exists public.push_tokens (
  token text primary key check (char_length(token) between 20 and 4096),
  user_id uuid not null references auth.users(id) on delete cascade,
  platform text not null check (platform in ('ios','android')),
  lang text not null default 'en' check (lang in ('en','zh')),
  cheers boolean not null default true,
  updated_at timestamptz not null default now()
);
create index if not exists push_tokens_user on public.push_tokens (user_id);
alter table public.push_tokens enable row level security;

create table if not exists public.cheer_pushes (
  group_id uuid not null references public.groups(id) on delete cascade,
  from_user uuid not null references auth.users(id) on delete cascade,
  to_user uuid not null references auth.users(id) on delete cascade,
  day date not null,
  sent_at timestamptz not null default now(),
  primary key (group_id, from_user, to_user, day)
);
alter table public.cheer_pushes enable row level security;
-- no policy and no grant on either table = no client access at all

-- This phone's token for the signed-in person (a phone that changes hands moves to the new person). Keeps at most
-- 10 phones per person, newest first.
create or replace function public.save_push_token(p_token text, p_platform text, p_lang text, p_cheers boolean)
returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := (select auth.uid());
begin
  if me is null then raise exception 'not_signed_in' using errcode = '28000'; end if;
  insert into public.push_tokens (token, user_id, platform, lang, cheers, updated_at)
  values (p_token, me, p_platform, case when p_lang = 'zh' then 'zh' else 'en' end, coalesce(p_cheers, true), now())
  on conflict (token) do update set user_id = excluded.user_id, platform = excluded.platform, lang = excluded.lang,
    cheers = excluded.cheers, updated_at = now();
  delete from public.push_tokens t where t.user_id = me and t.token in (
    select x.token from public.push_tokens x where x.user_id = me order by x.updated_at desc offset 10);
end $$;

-- Signing out on this phone: it stops getting notifications for that account.
create or replace function public.drop_push_token(p_token text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  delete from public.push_tokens t where t.token = p_token and t.user_id = (select auth.uid());
end $$;

revoke all on function public.save_push_token(text, text, text, boolean) from public, anon, authenticated;
revoke all on function public.drop_push_token(text) from public, anon, authenticated;
grant execute on function public.save_push_token(text, text, text, boolean) to authenticated;
grant execute on function public.drop_push_token(text) to authenticated;
revoke all on public.push_tokens, public.cheer_pushes from anon, authenticated;
