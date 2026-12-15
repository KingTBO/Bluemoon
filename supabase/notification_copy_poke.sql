-- 拍一拍 in English is "Poke", not "Nudge" (0.263.2; Tengbo, 2026-12-15: "在英文里 我希望是poke 而不是nudge").
-- Changes the two English notification titles, only where they still hold the old built-in words, so words Tengbo
-- has edited in the Table Editor are left alone. Safe to run twice. 中文 stays 拍了拍你.
update public.notification_copy
   set title = '{name} poked you 👋'
 where key in ('pat', 'pat_ask') and lang = 'en' and title = '{name} nudged you 👋';

update public.notification_copy
   set note = 'A friend taps Poke on someone who has not fasted for 3 days. {name} = who, {group} = group name. Sent by the server.'
 where key = 'pat' and lang = 'en' and note like 'A friend taps Nudge on%';
