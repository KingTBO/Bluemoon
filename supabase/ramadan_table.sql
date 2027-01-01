-- Ramadan's family table (0.190.0, Tengbo picked "A · Lanterns", 2026-12-09). Run once in Supabase > SQL Editor.
-- Safe to run again. It only adds: two columns on my_status (the children's seats), one argument to publish_me, and three
-- columns on group_board (a Ramadan fast today, its last two hours as a yes or no, the children's words). Nothing is
-- deleted and nothing else changes. The same lines are in supabase/friends.sql, which stays the full picture.
-- Until this runs, the app still works: the lanterns light from what the board already says, and child seats stay on
-- the phone that added them.

-- Ramadan's family table (0.190.0; Tengbo, 2026-12-09, picked "A · Lanterns"). A child has no phone and no account: the
-- parent's phone sends each child's nickname and today's word (full = a full day, half = a half-day practice fast, none =
-- not today), only in Ramadan mode, with the parent's own day. Nothing else about a child is stored. At most four.
alter table public.my_status add column if not exists kids jsonb not null default '[]'::jsonb
  check (jsonb_typeof(kids) = 'array' and jsonb_array_length(kids) <= 4);
alter table public.my_status add column if not exists kids_day date;

-- p_kids came with 0.190.0: [{"n":"Zayd","w":"full|half|none"}, ...] for the phone's today, or null to leave them alone.
drop function if exists public.publish_me(text, timestamptz, numeric, jsonb, boolean);
drop function if exists public.publish_me(text, timestamptz, numeric, jsonb, boolean, int);
create or replace function public.publish_me(p_state text, p_started_at timestamptz, p_goal_hours numeric, p_days jsonb default '[]', p_sacred boolean default false, p_streak int default null, p_kids jsonb default null)
returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := friends_private.me(); d jsonb; started timestamptz;
begin
  if p_streak is not null and (p_streak < 0 or p_streak > 9999) then raise exception 'bad_payload'; end if;
  if p_state not in ('fasting','resting','idle') then raise exception 'bad_payload'; end if;
  if p_state = 'fasting' and (p_started_at is null or p_goal_hours is null) then raise exception 'bad_payload'; end if;
  if p_days is null or jsonb_typeof(p_days) <> 'array' or jsonb_array_length(p_days) > 8 then raise exception 'bad_payload'; end if;
  started := case when p_state = 'fasting' then least(p_started_at, now() + interval '5 minutes') end;
  insert into public.my_status (user_id, state, started_at, goal_hours, sacred, updated_at)
  values (me, p_state, started, case when p_state = 'fasting' then p_goal_hours end, coalesce(p_sacred, false) and p_state = 'fasting', now())
  on conflict (user_id) do update set state = excluded.state, started_at = excluded.started_at,
    goal_hours = excluded.goal_hours, sacred = excluded.sacred, updated_at = now();
  for d in select * from jsonb_array_elements(p_days) loop
    begin
      insert into public.my_days (user_id, day, outcome, progress, goal_hours, sacred, updated_at)
      values (me, (d->>'day')::date, d->>'outcome', coalesce((d->>'progress')::real, 0), (d->>'goal_hours')::numeric, coalesce((d->>'sacred')::boolean, false), now())
      on conflict (user_id, day) do update set outcome = excluded.outcome, progress = excluded.progress,
        goal_hours = excluded.goal_hours, sacred = excluded.sacred, updated_at = now();
    exception when others then raise exception 'bad_payload';
    end;
  end loop;
  delete from public.my_days x where x.user_id = me and x.day < (now() at time zone 'utc')::date - 14;
  -- the streak, with the phone's own today (the newest of the days it sent)
  if p_streak is not null then
    begin
      update public.my_status t set streak = p_streak,
        streak_day = (select max((e->>'day')::date) from jsonb_array_elements(p_days) e)
      where t.user_id = me;
    exception when others then raise exception 'bad_payload';
    end;
  end if;
  -- the children's seats: a nickname of 1 to 20 letters and one of three words, nothing more
  if p_kids is not null then
    if jsonb_typeof(p_kids) <> 'array' or jsonb_array_length(p_kids) > 4 then raise exception 'bad_payload'; end if;
    if exists (select 1 from jsonb_array_elements(p_kids) k
               where jsonb_typeof(k) <> 'object' or (select count(*) from jsonb_object_keys(k)) <> 2
                 or jsonb_typeof(k->'n') <> 'string' or length(btrim(k->>'n')) not between 1 and 20
                 or coalesce(k->>'w', '') not in ('full','half','none')) then
      raise exception 'bad_payload';
    end if;
    update public.my_status t set
      kids = (select coalesce(jsonb_agg(jsonb_build_object('n', btrim(k->>'n'), 'w', k->>'w')), '[]'::jsonb) from jsonb_array_elements(p_kids) k),
      kids_day = (select max((e->>'day')::date) from jsonb_array_elements(p_days) e)
    where t.user_id = me;
  end if;
end $$;

do $$ begin
  if exists (select 1 from pg_proc p where p.oid = to_regprocedure('public.group_board(uuid,date,date)')
             and pg_get_function_result(p.oid) !~ 'near_iftar') then
    drop function public.group_board(uuid, date, date);
  end if;
end $$;
create or replace function public.group_board(p_gid uuid, p_today date, p_day date)
returns table(user_id uuid, display_name text, avatar text, is_me boolean, status text, progress real,
              goal_hours numeric, cheered_by_me boolean, cheers_received int, still_fasting boolean, goal_reached boolean,
              streak int, ramadan boolean, near_iftar boolean, kids jsonb)
language plpgsql stable security definer set search_path = '' as $$
declare me uuid := friends_private.me();
begin
  if not friends_private.is_member(p_gid) then raise exception 'not_member' using errcode = '42501'; end if;
  if not friends_private.day_ok(p_today) or p_day is null or p_day > p_today or p_day < p_today - 6 then raise exception 'bad_day'; end if;
  return query
  select m.user_id, p.display_name, p.avatar, m.user_id = me, st.o_status, st.o_progress, st.o_goal,
    exists (select 1 from public.cheers c where c.group_id = p_gid and c.from_user = me and c.to_user = m.user_id and c.day = p_day),
    case when m.user_id = me then (select count(*)::int from public.cheers c where c.group_id = p_gid and c.to_user = me and c.day = p_day) else 0 end,
    coalesce(m.sharing, false) and p_day = p_today and st.o_status in ('fasting', 'reached') and friends_private.fasting_now(s),
    coalesce(m.sharing, false) and (st.o_status = 'reached' or coalesce(x.outcome = 'fast' and x.progress >= 0.999, false)),
    case when coalesce(m.sharing, false) and p_day = p_today and coalesce(s.streak, 0) >= 2 and s.streak_day >= p_today - 1 then s.streak else 0 end,
    -- 0.190.0, Ramadan's family table: a Ramadan fast today (running, or ended at iftar); whether it is in its last two
    -- hours (a yes or no only: the iftar time itself would tell where they live); the children's words for today
    coalesce(m.sharing, false) and p_day = p_today and (coalesce(s.sacred and friends_private.fasting_now(s), false) or coalesce(x.sacred and x.outcome = 'fast', false)),
    coalesce(m.sharing, false) and p_day = p_today and st.o_status = 'fasting' and coalesce(s.sacred, false)
      and now() >= s.started_at + (s.goal_hours - 2) * interval '1 hour',
    case when coalesce(m.sharing, false) and p_day = p_today and s.kids_day between p_today - 1 and p_today + 1 then s.kids else '[]'::jsonb end
  from public.group_members m
  join public.profiles p on p.user_id = m.user_id
  left join public.my_status s on s.user_id = m.user_id
  left join public.my_days x on x.user_id = m.user_id and x.day = p_day,
  lateral friends_private.status_of(m.sharing, s, x, p_day, p_today) st
  where m.group_id = p_gid
  order by (m.user_id = me) desc, m.joined_at, m.user_id;
end $$;

-- who may call them: signed-in people only, as for every Friends function
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p
           where p.pronamespace = 'public'::regnamespace and p.proname in ('publish_me', 'group_board')
  loop
    execute format('revoke all on function %s from public, anon, authenticated', f.sig);
    execute format('grant execute on function %s to authenticated', f.sig);
  end loop;
end $$;
