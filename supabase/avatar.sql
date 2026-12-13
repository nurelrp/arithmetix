-- Arithmetix: the player's avatar (one of Karen's ten friends, 0–9), shown next to the name in the league.
-- Run once in Supabase → SQL Editor. Safe to run again.
alter table public.arx_profiles add column if not exists avatar smallint not null default 0;
alter table public.arx_profiles drop constraint if exists arx_profiles_avatar_check;
alter table public.arx_profiles add constraint arx_profiles_avatar_check check (avatar between 0 and 9);
