-- Friends knows Alicja's profile pictures (Bluemoon and 轻伴 0.330.0; Tengbo, 2026-12-28).
-- Run once on each server BEFORE the app that has them goes out: Bluemoon's Supabase (SQL editor, project
-- eqvdxzbnumuudkqfkyyb) and 轻伴's own server in Hangzhou. Safe to run again, changes no one's picture.
-- The eight new names join the list a picture may have. 'stars', 'tea' and 'drop' stay in it: people have them saved, and
-- the app shows each as the new picture that took its place (avatarOld in mobile/lib/core/avatar.dart).

alter table public.profiles drop constraint if exists profiles_avatar_check;
alter table public.profiles add constraint profiles_avatar_check check (avatar in (
  'redsun','sunrise','lantern','star','crescent','blue1','blue2','blue3','blue4','full','moon1','moon2','moon3',
  'stars','tea','drop'));
