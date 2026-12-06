-- Bluemoon 0.160.0: four more Cheer wordings, the take-care note for an unwell break, and the morning note when a break ends
-- (issue #366). Paste all of this into Supabase > SQL Editor and press Run. It only ADDS rows to notification_copy (the table
-- from notification_copy.sql); nothing is dropped and no existing row is touched. Safe to run twice: rows already there
-- (and your edits) are kept.
--
-- Run it BEFORE or AFTER deploying the cheer-push function: the old function only reads the key 'cheer', so these rows
-- change nothing until the new function is live. Deploy: supabase functions deploy cheer-push --no-verify-jwt
--
-- Cheers: cheer, cheer_b, cheer_c, cheer_d, cheer_e are the five wordings. Each cheer picks one at random, in the
-- friend's own language. Untick "active" on a row to take that wording out; if none is left, the built-in words are used.
-- The break notes are made on the phone (keys unwell_note, break_over_unwell, break_over_travel). The app
-- reads these rows when it opens; untick "active" (or empty the title) and the app goes back to its built-in words.

insert into public.notification_copy (key, lang, title, body, note) values
  ('cheer_b', 'en', '{name} sent you a shooting star ✨', '{group}', 'Cheer wording 2 of 5, picked at random. {name} = the friend, {group} = the group. Sent by the server.'),
  ('cheer_b', 'zh', '{name} 送你一颗流星 ✨', '{group}', '加油的第 2 种说法（共 5 种），随机选一种。{name} = 朋友，{group} = 小组。服务器发送。'),
  ('cheer_c', 'en', 'A little light from {name} 🌟', '{group}', 'Cheer wording 3 of 5, picked at random. {name} = the friend, {group} = the group. Sent by the server.'),
  ('cheer_c', 'zh', '{name} 为你送来一束光 🌟', '{group}', '加油的第 3 种说法（共 5 种），随机选一种。{name} = 朋友，{group} = 小组。服务器发送。'),
  ('cheer_d', 'en', '{name} sent a cheer your way 💪', '{group}', 'Cheer wording 4 of 5, picked at random. {name} = the friend, {group} = the group. Sent by the server.'),
  ('cheer_d', 'zh', '{name} 对你说了一声加油呀 💪', '{group}', '加油的第 4 种说法（共 5 种），随机选一种。{name} = 朋友，{group} = 小组。服务器发送。'),
  ('cheer_e', 'en', '{name} is cheering you on 🙌', '{group}', 'Cheer wording 5 of 5, picked at random. {name} = the friend, {group} = the group. Sent by the server.'),
  ('cheer_e', 'zh', '{name} 在为你打气 🙌', '{group}', '加油的第 5 种说法（共 5 种），随机选一种。{name} = 朋友，{group} = 小组。服务器发送。'),
  ('unwell_note', 'en', 'Take care of yourself 🍵', 'Nothing to do but rest. Your streak is safe.', 'Once, when someone marks themselves unwell and leaves the app (07:00 if that is in quiet hours). Not in Care mode. On the phone.'),
  ('unwell_note', 'zh', '照顾好自己 🍵', '什么都不用做，好好休息。连续记录不会断。', '有人标记自己身体不适并离开应用时发送一次（若在静音时段则 07:00）。关怀模式下不发。手机本地。'),
  ('break_over_unwell', 'en', 'Hoping you feel better 🌿', 'Your rest has ended. Start a fast only when you feel ready. There''s no rush.', 'The morning (08:00) after an unwell break ends. Not in Care mode, not if the break was ended early. On the phone.'),
  ('break_over_unwell', 'zh', '希望你好多了 🌿', '休养已经结束。等你觉得准备好了再开始断食，不用着急。', '身体不适的休息结束后的早晨（08:00）。关怀模式下不发，提前结束休息也不发。手机本地。'),
  ('break_over_travel', 'en', 'Your break is over ✨', 'Pick up where you left off whenever you like. No rush.', 'The morning (08:00) after a travel break ends. Not in Care mode, not if the break was ended early. On the phone.'),
  ('break_over_travel', 'zh', '休息结束了 ✨', '想接着断食的时候再开始就好，不用着急。', '旅行休息结束后的早晨（08:00）。关怀模式下不发，提前结束休息也不发。手机本地。')
on conflict (key, lang) do nothing;
