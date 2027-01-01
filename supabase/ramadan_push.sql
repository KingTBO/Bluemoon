-- Ramadan's two group notifications (0.200.0, Tengbo's go-ahead to deploy the push function, 2026-12-10):
--   * Suhoor wake-up: before dawn, someone in a group taps "Wake the table" and the others who turned on
--     "Wake me for suhoor" (Me > Notifications, off by default) get "Time for suhoor 🌙". One per group per night.
--   * Eid Mubarak: on Eid day "Send Eid Mubarak" reaches the person's groups as a notification. Once per sender, group
--     and day, only to phones that take cheers.
-- Paste all of this into Supabase > SQL Editor and press Run. Safe to run twice. It adds a column, two tables and one
-- function, and replaces save_push_token with the same function plus one optional argument (older apps keep working);
-- no existing data changes.
-- Until it runs, the app still works: the buttons answer "not ready yet" and nothing is sent.

-- This phone wants the suhoor wake-up (off until the person turns it on).
alter table public.push_tokens add column if not exists suhoor boolean not null default false;

-- Which group was woken on which night, and by whom: one wake per group per night (the night = the date of the dawn).
create table if not exists public.suhoor_wakes (
  group_id uuid not null references public.groups(id) on delete cascade,
  night date not null,
  from_user uuid not null references auth.users(id) on delete cascade,
  sent_at timestamptz not null default now(),
  primary key (group_id, night)
);
alter table public.suhoor_wakes enable row level security;

-- Which Eid greetings already went out: once per sender, group and day.
create table if not exists public.eid_pushes (
  group_id uuid not null references public.groups(id) on delete cascade,
  from_user uuid not null references auth.users(id) on delete cascade,
  day date not null,
  sent_at timestamptz not null default now(),
  primary key (group_id, from_user, day)
);
alter table public.eid_pushes enable row level security;
-- no policy and no grant on either table = no client access; the cheer-push Edge Function writes them (service role)
revoke all on public.suhoor_wakes, public.eid_pushes from anon, authenticated;

-- Members only: who woke this group on this night (their name), or nothing. Keeps rows a week.
create or replace function public.suhoor_woken(p_gid uuid, p_night date)
returns text language plpgsql stable security definer set search_path = '' as $$
begin
  if not friends_private.is_member(p_gid) then raise exception 'not_member' using errcode = '42501'; end if;
  return (select p.display_name from public.suhoor_wakes w join public.profiles p on p.user_id = w.from_user
          where w.group_id = p_gid and w.night = p_night);
end $$;
revoke all on function public.suhoor_woken(uuid, date) from public, anon, authenticated;
grant execute on function public.suhoor_woken(uuid, date) to authenticated;

-- save_push_token with the suhoor switch. p_suhoor null = leave it as it is (an app older than 0.200.0 never sends it).
drop function if exists public.save_push_token(text, text, text, boolean);
create or replace function public.save_push_token(p_token text, p_platform text, p_lang text, p_cheers boolean, p_suhoor boolean default null)
returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := (select auth.uid());
begin
  if me is null then raise exception 'not_signed_in' using errcode = '28000'; end if;
  insert into public.push_tokens (token, user_id, platform, lang, cheers, suhoor, updated_at)
  values (p_token, me, p_platform, case when p_lang = 'zh' then 'zh' else 'en' end, coalesce(p_cheers, true), coalesce(p_suhoor, false), now())
  on conflict (token) do update set user_id = excluded.user_id, platform = excluded.platform, lang = excluded.lang,
    cheers = excluded.cheers, suhoor = coalesce(p_suhoor, public.push_tokens.suhoor), updated_at = now();
  delete from public.push_tokens t where t.user_id = me and t.token in (
    select x.token from public.push_tokens x where x.user_id = me order by x.updated_at desc offset 10);
end $$;
revoke all on function public.save_push_token(text, text, text, boolean, boolean) from public, anon, authenticated;
grant execute on function public.save_push_token(text, text, text, boolean, boolean) to authenticated;

-- old rows go after a week
delete from public.suhoor_wakes where night < current_date - 7;
delete from public.eid_pushes where day < current_date - 7;

-- The words, editable in the Table Editor like every notification (empty title = the built-in words).
insert into public.notification_copy (key, lang, title, body, note) values
  ('suhoor_wake', 'en', 'Time for suhoor 🌙', '{name} woke {group}', 'Ramadan: someone taps Wake the table before dawn; only friends who turned on Wake me for suhoor. {name} = who woke, {group} = the group. Sent by the server.'),
  ('suhoor_wake', 'zh', '该吃封斋饭了 🌙', '{name} 叫醒了{group}', '斋月：有人在黎明前点了“叫醒大家”；只发给打开了“封斋叫醒我”的朋友。{name} = 叫醒的人，{group} = 小组。服务器发送。'),
  ('eid', 'en', 'Eid Mubarak 🌙', 'From {name} · {group}', 'Eid day: a friend taps Send Eid Mubarak. {name} = the friend, {group} = the group. Sent by the server.'),
  ('eid', 'zh', '开斋节快乐 🌙', '来自 {name} · {group}', '开斋节：朋友点了“送上开斋节祝福”。{name} = 朋友，{group} = 小组。服务器发送。')
on conflict (key, lang) do nothing;
