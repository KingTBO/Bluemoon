-- Fasting together (0.260.0; Tengbo picked "A + B · 一起断食 + 星座点亮", 2026-12-14, then asked for two ways):
--   * same time: someone asks their group to start at one time tonight; each keeps their own plan and goal;
--   * same plan: someone asks their group to do one plan today (13, 16, 18 or 20 hours); each starts when it suits them.
-- One ask per group and day. Others join or leave it; the asker is in from the start. Members only see it.
-- Nothing here is about anyone's body, weight or place, and nothing is ranked or counted beyond who is in.
--
-- Paste all of this into Supabase > SQL Editor and press Run. Safe to run twice. It adds three tables and four
-- functions; no existing data changes. Until it runs, the app still works and shows nothing of fasting together.

create table if not exists public.group_fasts (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups(id) on delete cascade,
  from_user uuid not null references auth.users(id) on delete cascade,
  day date not null, -- the asker's own date
  kind text not null check (kind in ('time', 'plan')),
  start_at timestamptz, -- same time: when everyone starts
  goal_hours numeric, -- same plan: the everyday plans only, never 24 or 36 hours
  created_at timestamptz not null default now(),
  unique (group_id, day),
  check ((kind = 'time' and start_at is not null and goal_hours is null)
      or (kind = 'plan' and start_at is null and goal_hours in (13, 16, 18, 20)))
);
create table if not exists public.group_fast_joins (
  fast_id uuid not null references public.group_fasts(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (fast_id, user_id)
);
create index if not exists group_fast_joins_user on public.group_fast_joins (user_id);
create index if not exists group_fasts_from on public.group_fasts (from_user);

-- Which asks already went out as a notification: once per ask (the cheer-push Edge Function writes it, service role).
create table if not exists public.group_fast_pushes (
  fast_id uuid primary key references public.group_fasts(id) on delete cascade,
  sent_at timestamptz not null default now()
);

alter table public.group_fasts enable row level security;
alter table public.group_fast_joins enable row level security;
alter table public.group_fast_pushes enable row level security;
-- no policy and no grant = no client access at all; the functions below are the only way in
revoke all on public.group_fasts, public.group_fast_joins, public.group_fast_pushes from anon, authenticated;

-- Ask the group. p_kind 'time' takes p_start (from now to 24 hours ahead), 'plan' takes p_hours (13, 16, 18, 20).
-- Returns the ask's id, or raises 'taken' when the group already has one for that day.
create or replace function public.ask_fast(p_gid uuid, p_today date, p_kind text, p_start timestamptz default null, p_hours numeric default null)
returns uuid language plpgsql security definer set search_path = '' as $$
declare me uuid := friends_private.me(); fid uuid;
begin
  if not friends_private.is_member(p_gid) then raise exception 'not_member' using errcode = '42501'; end if;
  if not friends_private.day_ok(p_today) then raise exception 'bad_day'; end if;
  if p_kind = 'time' then
    if p_start is null or p_start < now() - interval '5 minutes' or p_start > now() + interval '24 hours' then raise exception 'bad_time'; end if;
    p_hours := null;
  elsif p_kind = 'plan' then
    if p_hours is null or p_hours not in (13, 16, 18, 20) then raise exception 'bad_plan'; end if;
    p_start := null;
  else
    raise exception 'bad_kind';
  end if;
  -- yesterday's and older asks of this group go when a new one is made
  delete from public.group_fasts f where f.group_id = p_gid and f.day < p_today - 1;
  begin
    insert into public.group_fasts (group_id, from_user, day, kind, start_at, goal_hours)
    values (p_gid, me, p_today, p_kind, p_start, p_hours) returning id into fid;
  exception when unique_violation then
    raise exception 'taken';
  end;
  insert into public.group_fast_joins (fast_id, user_id) values (fid, me);
  return fid;
end $$;

-- The group's ask for a day, with who is in (people still in the group only), or no row.
create or replace function public.group_fast(p_gid uuid, p_today date)
returns table(id uuid, kind text, start_at timestamptz, goal_hours numeric, from_name text, from_me boolean, mine boolean, people jsonb)
language plpgsql stable security definer set search_path = '' as $$
declare me uuid := friends_private.me();
begin
  if not friends_private.is_member(p_gid) then raise exception 'not_member' using errcode = '42501'; end if;
  if not friends_private.day_ok(p_today) then raise exception 'bad_day'; end if;
  return query
  select f.id, f.kind, f.start_at, f.goal_hours, p.display_name, f.from_user = me,
    exists (select 1 from public.group_fast_joins j where j.fast_id = f.id and j.user_id = me),
    coalesce((select jsonb_agg(jsonb_build_object('user_id', j.user_id, 'display_name', q.display_name, 'avatar', q.avatar, 'is_me', j.user_id = me)
                               order by (j.user_id = f.from_user) desc, j.joined_at, j.user_id)
              from public.group_fast_joins j
              join public.group_members m on m.group_id = f.group_id and m.user_id = j.user_id
              join public.profiles q on q.user_id = j.user_id
              where j.fast_id = f.id), '[]'::jsonb)
  from public.group_fasts f
  join public.profiles p on p.user_id = f.from_user
  where f.group_id = p_gid and f.day = p_today;
end $$;

-- Join an ask of one of your groups. Joining twice does nothing.
create or replace function public.join_fast(p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := friends_private.me(); gid uuid;
begin
  select f.group_id into gid from public.group_fasts f where f.id = p_id;
  if gid is null then raise exception 'gone'; end if;
  if not friends_private.is_member(gid) then raise exception 'not_member' using errcode = '42501'; end if;
  insert into public.group_fast_joins (fast_id, user_id) values (p_id, me) on conflict do nothing;
end $$;

-- Leave an ask. When the last person leaves, the ask itself goes, so the group can make another that day.
create or replace function public.leave_fast(p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := friends_private.me();
begin
  delete from public.group_fast_joins j where j.fast_id = p_id and j.user_id = me;
  delete from public.group_fasts f where f.id = p_id and not exists (select 1 from public.group_fast_joins j where j.fast_id = f.id);
end $$;

-- who may call them: signed-in people only, as for every Friends function
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p
           where p.pronamespace = 'public'::regnamespace and p.proname in ('ask_fast', 'group_fast', 'join_fast', 'leave_fast')
  loop
    execute format('revoke all on function %s from public, anon, authenticated', f.sig);
    execute format('grant execute on function %s to authenticated', f.sig);
  end loop;
end $$;
