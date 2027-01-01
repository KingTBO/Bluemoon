-- Bluemoon 0.260.0: the words of the two notifications of fasting together. Paste all of this into Supabase > SQL Editor
-- and press Run. It only ADDS rows to notification_copy (the table from notification_copy.sql); nothing is dropped and no
-- existing row is touched. Safe to run twice: rows already there (and your edits) are kept.
--
-- together      on the phone, for someone who joined a "same time" ask: when the group's start time comes, only if they
--               are not fasting yet. {group} = the group's name. One note, nothing after it.
-- together_ask  sent by cheer-push to the others in a group when someone asks it to fast together: once per ask.
--               {name} = who asked, {group} = the group's name. No time in it (each phone has its own clock and zone).
-- together_plan the same for a "same plan" ask. {plan} = 13:11, 16:8, 18:6 or 20:4.

insert into public.notification_copy (key, lang, title, body, note) values
  ('together', 'en', 'Starting together now ✨', '{group} starts now. Tap to start your fast.', 'Fasting together, same time: at the start time, for people who joined and are not fasting yet. On the phone. {group} = group name.'),
  ('together', 'zh', '一起开始吧 ✨', '「{group}」现在开始。点一下开始你的断食。', '一起断食（同一时间）：到开始时间，给已加入且还没开始断食的人。手机本地。{group} = 小组名。'),
  ('together_ask', 'en', '{name} wants to fast together ✨', '{group} · Open to see the time and join.', 'Fasting together, same time: sent once to the group when someone asks. {name} = who asked, {group} = group name.'),
  ('together_ask', 'zh', '{name} 想一起断食 ✨', '{group} · 打开看看时间，一起加入。', '一起断食（同一时间）：有人发起时给小组发一次。{name} = 发起人，{group} = 小组名。'),
  ('together_plan', 'en', '{name} asks: {plan} together today ✨', '{group} · Open to join.', 'Fasting together, same plan: sent once to the group when someone asks. {plan} = 13:11, 16:8, 18:6 or 20:4.'),
  ('together_plan', 'zh', '{name} 发起：今天一起 {plan} ✨', '{group} · 打开加入。', '一起断食（同一计划）：有人发起时给小组发一次。{plan} = 13:11、16:8、18:6 或 20:4。')
on conflict (key, lang) do nothing;
