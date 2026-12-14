-- 拍一拍 / a nudge between friends (0.262.0; Tengbo, 2026-12-14: "如果朋友很久没断食了 可以提醒他", then picked the gentle
-- one: "改成拍一拍 … 今晚一起断食"). When a friend has not fasted for three days, their row in the group gets a button.
-- One tap sends "Maya 拍了拍你 👋 · 今晚一起断食吗？". The app itself never reminds anyone: only a friend can, by hand.
--   * only someone whose last three days show no fast: never someone resting (time off, a cheat day) or who stopped sharing;
--   * once per sender and friend in seven days;
--   * anyone can turn it off (Me > Notifications), and Care mode turns it off by itself: then nobody sees the button;
--   * no count of days, no ranking, nothing about anyone's fast.
--
-- Paste all of this into Supabase > SQL Editor and press Run. Safe to run twice. It adds two tables and three
-- functions; no existing data changes. Until it runs, the app still works and shows nothing of it.

create table if not exists public.group_pats (
  group_id uuid not null references public.groups(id) on delete cascade,
  from_user uuid not null references auth.users(id) on delete cascade,
  to_user uuid not null references auth.users(id) on delete cascade,
  day date not null, -- the sender's own date
  created_at timestamptz not null default now(),
  pushed boolean not null default false, -- the notification went out (the cheer-push Edge Function sets it, service role)
  primary key (from_user, to_user, day)
);
create index if not exists group_pats_to on public.group_pats (to_user, day);
create index if not exists group_pats_group on public.group_pats (group_id);

-- People who do not want to be nudged. A row = off.
create table if not exists public.pat_off (
  user_id uuid primary key references auth.users(id) on delete cascade,
  at timestamptz not null default now()
);

alter table public.group_pats enable row level security;
alter table public.pat_off enable row level security;
-- no policy and no grant = no client access at all; the functions below are the only way in
revoke all on public.group_pats, public.pat_off from anon, authenticated;

-- Whether a member may be nudged today: in the group for three days, sharing, not switched off, and the last three
-- days (today and the two before) all show 'none': not fasting, not resting.
create or replace function friends_private.pattable(p_gid uuid, p_to uuid, p_today date) returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare m public.group_members; s public.my_status; x public.my_days; d date; st text;
begin
  select * into m from public.group_members g where g.group_id = p_gid and g.user_id = p_to;
  if m.user_id is null or not m.sharing or m.joined_at > now() - interval '3 days' then return false; end if;
  if exists (select 1 from public.pat_off o where o.user_id = p_to) then return false; end if;
  select * into s from public.my_status t where t.user_id = p_to;
  for d in select generate_series(p_today - 2, p_today, interval '1 day')::date loop
    x := null;
    select * into x from public.my_days y where y.user_id = p_to and y.day = d;
    select r.o_status into st from friends_private.status_of(m.sharing, s, x, d, p_today) r;
    if st is distinct from 'none' then return false; end if;
  end loop;
  return true;
end $$;
revoke all on function friends_private.pattable(uuid, uuid, date) from public, anon, authenticated;

-- Nudge a friend. Raises 'not_pattable' when they fasted or rest, 'patted' when you nudged them in the last seven days.
create or replace function public.pat_friend(p_gid uuid, p_to uuid, p_today date) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := friends_private.me();
begin
  if not friends_private.is_member(p_gid) then raise exception 'not_member' using errcode = '42501'; end if;
  if p_to = me then raise exception 'bad_target'; end if;
  if not friends_private.day_ok(p_today) then raise exception 'bad_day'; end if;
  if not friends_private.pattable(p_gid, p_to, p_today) then raise exception 'not_pattable'; end if;
  if exists (select 1 from public.group_pats p where p.from_user = me and p.to_user = p_to and p.day > p_today - 7) then raise exception 'patted'; end if;
  delete from public.group_pats p where p.day < p_today - 14;
  insert into public.group_pats (group_id, from_user, to_user, day) values (p_gid, me, p_to, p_today);
end $$;

-- What the group page needs, in one row: who you may nudge now (can), who you nudged in the last seven days (done),
-- and who nudged you today or yesterday in this group (to_me: names only).
create or replace function public.group_pats(p_gid uuid, p_today date)
returns table(can jsonb, done jsonb, to_me jsonb, off boolean)
language plpgsql stable security definer set search_path = '' as $$
declare me uuid := friends_private.me();
begin
  if not friends_private.is_member(p_gid) then raise exception 'not_member' using errcode = '42501'; end if;
  if not friends_private.day_ok(p_today) then raise exception 'bad_day'; end if;
  return query select
    coalesce((select jsonb_agg(m.user_id) from public.group_members m
              where m.group_id = p_gid and m.user_id <> me and friends_private.pattable(p_gid, m.user_id, p_today)
                and not exists (select 1 from public.group_pats p where p.from_user = me and p.to_user = m.user_id and p.day > p_today - 7)), '[]'::jsonb),
    coalesce((select jsonb_agg(distinct p.to_user) from public.group_pats p
              join public.group_members m on m.group_id = p_gid and m.user_id = p.to_user
              where p.from_user = me and p.day > p_today - 7), '[]'::jsonb),
    coalesce((select jsonb_agg(q.display_name order by p.created_at) from public.group_pats p
              join public.group_members m on m.group_id = p.group_id and m.user_id = p.from_user
              join public.profiles q on q.user_id = p.from_user
              where p.group_id = p_gid and p.to_user = me and p.day >= p_today - 1), '[]'::jsonb),
    exists (select 1 from public.pat_off o where o.user_id = me);
end $$;

-- Turn nudges to you on or off (Me > Notifications; Care mode turns them off by itself).
create or replace function public.set_pats(p_on boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := friends_private.me();
begin
  if coalesce(p_on, true) then delete from public.pat_off o where o.user_id = me;
  else insert into public.pat_off (user_id) values (me) on conflict do nothing;
  end if;
end $$;

-- who may call them: signed-in people only, as for every Friends function
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p
           where p.pronamespace = 'public'::regnamespace and p.proname in ('pat_friend', 'group_pats', 'set_pats')
  loop
    execute format('revoke all on function %s from public, anon, authenticated', f.sig);
    execute format('grant execute on function %s to authenticated', f.sig);
  end loop;
end $$;

-- The words, editable in the Table Editor like every notification. {name} = who nudged, {group} = the group's name.
-- pat      when the group has no ask to fast together today
-- pat_ask  when it has one (no clock time in the words: each phone has its own zone)
insert into public.notification_copy (key, lang, title, body, note) values
  ('pat', 'en', '{name} nudged you 👋', 'Fast together tonight? · {group}', 'A friend taps Nudge on someone who has not fasted for 3 days. {name} = who, {group} = group name. Sent by the server.'),
  ('pat', 'zh', '{name} 拍了拍你 👋', '今晚一起断食吗？ · {group}', '拍一拍：朋友 3 天没断食时，朋友手动发。{name} = 谁拍的，{group} = 小组名。服务器发送。'),
  ('pat_ask', 'en', '{name} nudged you 👋', '{group} is fasting together today. Join in?', 'The same, when the group already has an ask to fast together today.'),
  ('pat_ask', 'zh', '{name} 拍了拍你 👋', '「{group}」今天要一起断食，来吗？', '同上，小组今天已经有人发起一起断食时。')
on conflict (key, lang) do nothing;
