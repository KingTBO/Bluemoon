-- Bluemoon 0.154.0: the words of every notification, editable by Tengbo (2026-12-04).
-- Paste all of this into Supabase > SQL Editor and press Run. It only ADDS one table and its starting rows; nothing is
-- dropped and no existing data is touched. Safe to run twice: rows already there (and your edits) are kept.
--
-- How to change a notification's words: Supabase > Table Editor > notification_copy, double-click a title or body,
-- type, press Enter. Cheers use the new words at once; the app picks up the others the next time it is opened.
-- Words in {braces} are filled in for you (the note column says which ones a row can use). Keep the braces as they are.
-- Untick "active" (or empty the title) and the app goes back to its built-in words for that row.
-- Only the dashboard can change this table; the app and the cheer-push function only read it.

create table if not exists public.notification_copy (
  key text not null check (key ~ '^[a-z_]{2,32}$'),
  lang text not null check (lang in ('en','zh')),
  title text not null check (char_length(title) <= 80),
  body text not null default '' check (char_length(body) <= 200),
  note text not null default '',
  active boolean not null default true,
  updated_at timestamptz not null default now(),
  primary key (key, lang)
);
alter table public.notification_copy enable row level security;

drop policy if exists "anyone reads notification words" on public.notification_copy;
create policy "anyone reads notification words" on public.notification_copy for select to anon, authenticated using (true);
revoke insert, update, delete, truncate on public.notification_copy from anon, authenticated;
grant select on public.notification_copy to anon, authenticated;

create or replace function public.notification_copy_touch() returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end $$;
drop trigger if exists notification_copy_touch on public.notification_copy;
create trigger notification_copy_touch before update on public.notification_copy
  for each row execute function public.notification_copy_touch();

insert into public.notification_copy (key, lang, title, body, note) values
  ('cheer', 'en', '{name} is cheering for you now! ✨', '{group}', 'A friend cheers you. {name} = the friend, {group} = the group. Sent by the server.'),
  ('cheer', 'zh', '{name} 正在为你加油！✨', '{group}', '朋友为你加油。{name} = 朋友，{group} = 小组。服务器发送。'),
  ('goal', 'en', 'Congratulations! You just managed to fast {hours} hours 🎉', 'Time to enjoy your meal!', 'Your fast reaches its goal. {hours} = the goal. On the phone.'),
  ('goal', 'zh', '恭喜！你刚刚完成了 {hours} 小时断食 🎉', '好好享受这一餐吧！', '断食达到目标。{hours} = 目标小时数。手机本地。'),
  ('check', 'en', 'Hey, still fasting? 👋', 'It''s been 4 hours past your goal. Time to listen to your body.', 'Still fasting 4 hours past the goal. {hours} = hours so far. On the phone.'),
  ('check', 'zh', '嘿，还在断食吗？👋', '已经超过目标四个小时了，别硬撑哦', '超过目标 4 小时仍在断食。{hours} = 已断食小时数。手机本地。'),
  ('check_care', 'en', 'Time to eat something?', 'You''ve been fasting for {hours} hours.', 'NOT USED for now: no check-in in Care mode (Tengbo, 2026-12-05). {hours} = hours so far.'),
  ('check_care', 'zh', '该吃点东西了吗？', '你已经断食 {hours} 小时了。', '暂不使用：关怀模式下不发提醒（2026-12-05）。{hours} = 已断食小时数。'),
  ('start', 'en', 'Ready for your {plan}? 🌙', 'Finish your last bite and tap to start.', 'Daily at the usual start time (off unless switched on). {plan} = 16:8 etc, {time} = the time.'),
  ('start', 'zh', '准备好开始 {plan} 了吗？🌙', '吃完最后一口，点一下开始吧。', '每天通常开始时间（默认关闭）。{plan} = 16:8 等，{time} = 时间。')
on conflict (key, lang) do nothing;
