-- Arithmetix: accounts, weekly league and progress copies. Run once in Supabase → SQL Editor.
-- The app uses only the public key and the signed-in user's own token.

-- Public profile: the name and weekly XP everyone sees in the league.
create table if not exists public.arx_profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 2 and 16),
  week date not null,
  week_xp integer not null default 0 check (week_xp between 0 and 50000),
  xp integer not null default 0 check (xp between 0 and 10000000),
  streak integer not null default 0 check (streak between 0 and 100000),
  updated_at timestamptz not null default now()
);
create index if not exists arx_profiles_week on public.arx_profiles (week, week_xp desc);

alter table public.arx_profiles enable row level security;

drop policy if exists "league is public" on public.arx_profiles;
create policy "league is public" on public.arx_profiles for select to anon, authenticated using (true);

drop policy if exists "own profile insert" on public.arx_profiles;
create policy "own profile insert" on public.arx_profiles for insert to authenticated with check (auth.uid() = id);

drop policy if exists "own profile update" on public.arx_profiles;
create policy "own profile update" on public.arx_profiles for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

-- Private copy of the progress, so it survives a new phone.
create table if not exists public.arx_progress (
  id uuid primary key references auth.users (id) on delete cascade,
  data jsonb not null,
  updated_at timestamptz not null default now(),
  check (octet_length(data::text) < 100000)
);

alter table public.arx_progress enable row level security;

drop policy if exists "own progress read" on public.arx_progress;
create policy "own progress read" on public.arx_progress for select to authenticated using (auth.uid() = id);

drop policy if exists "own progress insert" on public.arx_progress;
create policy "own progress insert" on public.arx_progress for insert to authenticated with check (auth.uid() = id);

drop policy if exists "own progress update" on public.arx_progress;
create policy "own progress update" on public.arx_progress for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

-- keep updated_at honest
create or replace function public.arx_touch() returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end $$;

drop trigger if exists arx_profiles_touch on public.arx_profiles;
create trigger arx_profiles_touch before insert or update on public.arx_profiles for each row execute function public.arx_touch();
drop trigger if exists arx_progress_touch on public.arx_progress;
create trigger arx_progress_touch before insert or update on public.arx_progress for each row execute function public.arx_touch();
