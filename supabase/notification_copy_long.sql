-- Bluemoon 0.252.0: the check-in during a custom fast longer than 36 hours ("{hours} hours in. Feeling OK?"), at 36, 48
-- and 60 hours, quiet. Paste all of this into Supabase > SQL Editor and press Run. It only ADDS rows to
-- notification_copy (the table from notification_copy.sql); nothing is dropped and no existing row is touched. Safe to run
-- twice: rows already there (and your edits) are kept. Not needed for it to work: without these rows the phone uses the
-- same words built in. Made on the phone (key long_check); untick "active" and the app goes back to its built-in words.

insert into public.notification_copy (key, lang, title, body, note) values
  ('long_check', 'en', '{hours} hours in. Feeling OK?', 'If you feel dizzy or unwell, end your fast and eat something light.', 'A custom fast over 36 hours: at 36, 48 and 60 hours, before the goal, without sound. {hours} = hours so far. Not in Care mode. On the phone.'),
  ('long_check', 'zh', '已断食 {hours} 小时，感觉还好吗？', '如果头晕或不舒服，就结束断食，吃点清淡的。', '自定义断食超过 36 小时时：在 36、48、60 小时（目标之前）各一次，不响。{hours} = 已断食小时数。关怀模式下不发。手机本地。')
on conflict (key, lang) do nothing;
