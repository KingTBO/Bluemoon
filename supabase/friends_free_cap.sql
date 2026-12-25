-- Friends is free: one group of up to 4 people (Tengbo, 2026-12-19; 6 from 0.272.0, 2026-12-17). Bluemoon 0.274.0.
-- Run once in the Supabase SQL editor (project eqvdxzbnumuudkqfkyyb). Safe to run again.
-- Nobody is removed: people already in 2 or 3 groups keep them, and groups with more than 4 people keep everyone,
-- but a full group takes no one new and nobody can make or join a second group.
-- Later, with the paid membership, these caps become 3 groups of 10 for members who pay.

alter table public.groups alter column max_members set default 4;
update public.groups set max_members = 4 where max_members > 4;

create or replace function public.create_group(p_name text) returns table(group_id uuid, code text)
language plpgsql security definer set search_path = '' as $$
declare me uuid := friends_private.me(); gid uuid; c text;
begin
  perform 1 from public.profiles p where p.user_id = me for update;
  if not found then raise exception 'no_profile'; end if;
  if (select count(*) from public.group_members m where m.user_id = me) >= 1 then raise exception 'group_cap'; end if;
  insert into public.groups (name) values (btrim(p_name)) returning id into gid;
  insert into public.group_members (group_id, user_id, role) values (gid, me, 'owner');
  c := friends_private.new_code();
  insert into public.group_invites (group_id, code, created_by) values (gid, c, me);
  return query select gid, c;
end $$;

create or replace function public.join_group(p_code text) returns table(status text, group_id uuid)
language plpgsql security definer set search_path = '' as $$
declare me uuid := friends_private.me(); inv public.group_invites; g public.groups;
begin
  perform 1 from public.profiles p where p.user_id = me for update;
  if not found then return query select 'no_profile'::text, null::uuid; return; end if;
  delete from public.join_attempts a where a.user_id = me and a.at < now() - interval '1 day';
  if (select count(*) from public.join_attempts a where a.user_id = me and not a.ok and a.at > now() - interval '1 hour') >= 10 then
    return query select 'too_many'::text, null::uuid; return;
  end if;
  select i.* into inv from public.group_invites i where i.code = friends_private.norm_code(p_code) and i.revoked_at is null and i.expires_at > now();
  if not found then
    insert into public.join_attempts (user_id, ok) values (me, false);
    return query select 'invalid'::text, null::uuid; return;
  end if;
  select x.* into g from public.groups x where x.id = inv.group_id for update;
  if exists (select 1 from public.group_members m where m.group_id = g.id and m.user_id = me) then
    return query select 'already'::text, g.id; return;
  end if;
  if (select count(*) from public.group_members m where m.group_id = g.id) >= g.max_members then
    return query select 'full'::text, null::uuid; return;
  end if;
  if (select count(*) from public.group_members m where m.user_id = me) >= 1 then
    return query select 'cap'::text, null::uuid; return;
  end if;
  insert into public.group_members (group_id, user_id) values (g.id, me);
  insert into public.join_attempts (user_id, ok) values (me, true);
  return query select 'ok'::text, g.id;
end $$;
