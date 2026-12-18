-- Bluemoon 0.188.0: the words of the Ramadan notifications (Ramadan mode, step 4 of 7). Paste all of this into Supabase >
-- SQL Editor and press Run. It only ADDS rows to notification_copy (the table from notification_copy.sql); nothing is
-- dropped and no existing row is touched. Safe to run twice: rows already there (and your edits) are kept.
--
-- All three are made on the phone, only in Ramadan mode. iftar replaces "Goal reached" on a Ramadan day (0.186.0);
-- suhoor and prayer are reminders the person switches on in Prayer times > Reminders. No call to prayer, no emoji: the
-- Muslim reader checks these words in January. The app reads these rows when it opens; untick "active" (or empty the
-- title) and the app goes back to its built-in words.

insert into public.notification_copy (key, lang, title, body, note) values
  ('iftar', 'en', 'Iftar time', 'The sun has set. Time to break your fast.', 'Ramadan: the day''s fast reaches iftar (sunset). On the phone, rings at any hour.'),
  ('iftar', 'zh', '开斋时间到了', '太阳已经落下，可以开斋了。', '斋月：当天的斋戒到开斋时间（日落）。手机本地，任何时间都会响。'),
  ('suhoor', 'en', 'Suhoor ends at {time}', 'Half an hour left to eat and drink.', 'Ramadan, if switched on: half an hour before dawn. {time} = when suhoor ends (Fajr). On the phone.'),
  ('suhoor', 'zh', '封斋结束于 {time}', '还有半小时可以吃喝。', '斋月，开启后：黎明前半小时。{time} = 封斋结束时间（晨礼）。手机本地。'),
  ('prayer', 'en', '{prayer} · {time}', 'Time for {prayer}.', 'Ramadan, for each prayer switched on. {prayer} = Fajr, Dhuhr, Asr, Maghrib or Isha, {time} = its time. On the phone.'),
  ('prayer', 'zh', '{prayer} · {time}', '{prayer}时间到了。', '斋月，每个开启的礼拜。{prayer} = 晨礼、晌礼、晡礼、昏礼或宵礼，{time} = 时间。手机本地。')
on conflict (key, lang) do nothing;
