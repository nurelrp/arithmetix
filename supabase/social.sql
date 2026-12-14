-- Arithmetix (Mental Math) 1.4–1.5: league tiers, friends and duels, teacher classes, weekend tournament.
-- Run once in Supabase → SQL Editor (the whole file at once). Safe to run again.

-- ---------- 1. League tiers: 0 bronze, 1 silver, 2 gold, 3 sapphire, 4 diamond ----------
alter table public.arx_profiles add column if not exists tier smallint not null default 0;
alter table public.arx_profiles drop constraint if exists arx_profiles_tier_check;
alter table public.arx_profiles add constraint arx_profiles_tier_check check (tier between 0 and 4);

-- the friend code: eight letters and digits from the player's id (two players could share one: then it is not accepted)
alter table public.arx_profiles add column if not exists code text generated always as (upper(substr(replace(id::text, '-', ''), 1, 8))) stored;
create index if not exists arx_profiles_code on public.arx_profiles (code);
create index if not exists arx_profiles_tier_week on public.arx_profiles (tier, week, week_xp desc);

-- only the weekly job may change a tier: from the app it stays as it was
create or replace function public.arx_keep_tier() returns trigger language plpgsql as $$
begin
  if coalesce(auth.role(), '') in ('authenticated', 'anon') then
    if tg_op = 'INSERT' then new.tier = 0; else new.tier = old.tier; end if;
  end if;
  return new;
end $$;
drop trigger if exists arx_profiles_keep_tier on public.arx_profiles;
create trigger arx_profiles_keep_tier before insert or update on public.arx_profiles for each row execute function public.arx_keep_tier();

-- Closes the week that just ended (Bishkek time): in every tier the best go up, the last go down,
-- and a player who did not practise at all that week goes one tier down.
create or replace function public.arx_close_week() returns void language plpgsql security definer set search_path = public as $$
declare
  last_week date := (date_trunc('week', now() at time zone 'Asia/Bishkek'))::date - 7;
begin
  with ranked as (
    select id,
           row_number() over (partition by tier order by week_xp desc) as r,
           count(*) over (partition by tier) as n
    from arx_profiles
    where week = last_week and week_xp > 0
  )
  update arx_profiles p
  set tier = least(4, greatest(0, p.tier
    + case when ranked.r <= least(3, ceil(ranked.n / 3.0)) then 1
           when ranked.n >= 5 and ranked.r > ranked.n - least(3, floor(ranked.n / 3.0)) then -1
           else 0 end))
  from ranked
  where p.id = ranked.id;

  update arx_profiles set tier = tier - 1 where tier > 0 and week < last_week;
end $$;
revoke all on function public.arx_close_week() from public, anon, authenticated;

-- every Monday at 00:05 in Bishkek (Sunday 18:05 UTC)
create extension if not exists pg_cron;
select cron.schedule('arx-close-week', '5 18 * * 0', 'select public.arx_close_week()');

-- ---------- 2. Friends (both ways) ----------
create table if not exists public.arx_friends (
  user_id uuid not null references auth.users (id) on delete cascade,
  friend_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, friend_id),
  check (user_id <> friend_id)
);
alter table public.arx_friends enable row level security;
drop policy if exists "own friends" on public.arx_friends;
create policy "own friends" on public.arx_friends for select to authenticated using (auth.uid() = user_id);
drop policy if exists "remove a friend" on public.arx_friends;
create policy "remove a friend" on public.arx_friends for delete to authenticated using (auth.uid() in (user_id, friend_id));

-- Adds a friend by code (for both players). Returns the friend's id, or null when there is no such code.
create or replace function public.arx_add_friend(friend_code text) returns uuid language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  other uuid;
begin
  if me is null then raise exception 'not signed in'; end if;
  if (select count(*) from arx_profiles where code = upper(btrim(friend_code))) <> 1 then return null; end if;
  select id into other from arx_profiles where code = upper(btrim(friend_code));
  if other = me then return null; end if;
  insert into arx_friends (user_id, friend_id) values (me, other), (other, me) on conflict do nothing;
  return other;
end $$;
revoke all on function public.arx_add_friend(text) from public, anon;
grant execute on function public.arx_add_friend(text) to authenticated;

-- ---------- 3. Duels: the same 10 examples (from one seed) for both, more right answers wins, then less time ----------
create table if not exists public.arx_duels (
  id uuid primary key default gen_random_uuid(),
  from_id uuid not null references auth.users (id) on delete cascade,
  to_id uuid not null references auth.users (id) on delete cascade,
  seed integer not null,
  from_score smallint not null check (from_score between 0 and 10),
  from_ms integer not null check (from_ms between 1 and 3600000),
  to_score smallint check (to_score between 0 and 10),
  to_ms integer check (to_ms between 1 and 3600000),
  created_at timestamptz not null default now(),
  check (from_id <> to_id)
);
create index if not exists arx_duels_to on public.arx_duels (to_id, created_at desc);
create index if not exists arx_duels_from on public.arx_duels (from_id, created_at desc);
alter table public.arx_duels enable row level security;
drop policy if exists "my duels" on public.arx_duels;
create policy "my duels" on public.arx_duels for select to authenticated using (auth.uid() in (from_id, to_id));
drop policy if exists "challenge a friend" on public.arx_duels;
create policy "challenge a friend" on public.arx_duels for insert to authenticated
  with check (from_id = auth.uid() and to_score is null and to_ms is null
              and exists (select 1 from public.arx_friends f where f.user_id = auth.uid() and f.friend_id = to_id));
drop policy if exists "remove a duel" on public.arx_duels;
create policy "remove a duel" on public.arx_duels for delete to authenticated using (auth.uid() in (from_id, to_id));

-- The friend's answer to a duel: only once, only by the player who was challenged.
create or replace function public.arx_answer_duel(duel uuid, score integer, ms integer) returns void language plpgsql security definer set search_path = public as $$
begin
  if score not between 0 and 10 or ms not between 1 and 3600000 then raise exception 'bad result'; end if;
  update arx_duels set to_score = score, to_ms = ms where id = duel and to_id = auth.uid() and to_score is null;
end $$;
revoke all on function public.arx_answer_duel(uuid, integer, integer) from public, anon;
grant execute on function public.arx_answer_duel(uuid, integer, integer) to authenticated;

-- ---------- 4. Teacher classes: a class code, members, homework (free) ----------
create table if not exists public.arx_classes (
  id uuid primary key default gen_random_uuid(),
  code text not null unique default upper(substr(md5(random()::text), 1, 6)),
  name text not null check (char_length(btrim(name)) between 2 and 40),
  teacher uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);
create table if not exists public.arx_class_members (
  class_id uuid not null references public.arx_classes (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (class_id, user_id)
);
create table if not exists public.arx_homework (
  id uuid primary key default gen_random_uuid(),
  class_id uuid not null references public.arx_classes (id) on delete cascade,
  lesson text not null check (char_length(lesson) between 1 and 20),
  due date not null,
  created_at timestamptz not null default now()
);
alter table public.arx_classes enable row level security;
alter table public.arx_class_members enable row level security;
alter table public.arx_homework enable row level security;

-- in the class as a member or as its teacher (security definer: no policy loops)
create or replace function public.arx_in_class(c uuid) returns boolean language sql security definer stable set search_path = public as $$
  select exists (select 1 from arx_class_members where class_id = c and user_id = auth.uid())
      or exists (select 1 from arx_classes where id = c and teacher = auth.uid())
$$;
create or replace function public.arx_teaches(c uuid) returns boolean language sql security definer stable set search_path = public as $$
  select exists (select 1 from arx_classes where id = c and teacher = auth.uid())
$$;

drop policy if exists "see my classes" on public.arx_classes;
create policy "see my classes" on public.arx_classes for select to authenticated using (public.arx_in_class(id));
drop policy if exists "create a class" on public.arx_classes;
create policy "create a class" on public.arx_classes for insert to authenticated with check (teacher = auth.uid());
drop policy if exists "change my class" on public.arx_classes;
create policy "change my class" on public.arx_classes for update to authenticated using (teacher = auth.uid()) with check (teacher = auth.uid());
drop policy if exists "delete my class" on public.arx_classes;
create policy "delete my class" on public.arx_classes for delete to authenticated using (teacher = auth.uid());

drop policy if exists "see classmates" on public.arx_class_members;
create policy "see classmates" on public.arx_class_members for select to authenticated using (public.arx_in_class(class_id));
drop policy if exists "leave or remove" on public.arx_class_members;
create policy "leave or remove" on public.arx_class_members for delete to authenticated using (user_id = auth.uid() or public.arx_teaches(class_id));

drop policy if exists "see homework" on public.arx_homework;
create policy "see homework" on public.arx_homework for select to authenticated using (public.arx_in_class(class_id));
drop policy if exists "give homework" on public.arx_homework;
create policy "give homework" on public.arx_homework for insert to authenticated with check (public.arx_teaches(class_id));
drop policy if exists "remove homework" on public.arx_homework;
create policy "remove homework" on public.arx_homework for delete to authenticated using (public.arx_teaches(class_id));

-- Joins a class by its code. Returns the class id, or null when there is no such code.
create or replace function public.arx_join_class(class_code text) returns uuid language plpgsql security definer set search_path = public as $$
declare
  c uuid;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  select id into c from arx_classes where code = upper(btrim(class_code));
  if c is null then return null; end if;
  insert into arx_class_members (class_id, user_id) values (c, auth.uid()) on conflict do nothing;
  return c;
end $$;
revoke all on function public.arx_join_class(text) from public, anon;
grant execute on function public.arx_join_class(text) to authenticated;

-- the teacher sees which lessons the students have finished
drop policy if exists "teacher reads class progress" on public.arx_progress;
create policy "teacher reads class progress" on public.arx_progress for select to authenticated
  using (exists (select 1 from public.arx_class_members m join public.arx_classes c on c.id = m.class_id
                 where m.user_id = arx_progress.id and c.teacher = auth.uid()));

-- ---------- 5. Weekend tournament: «Молния» with the same examples for everyone on Saturday and Sunday ----------
create table if not exists public.arx_tourney (
  week date not null,
  user_id uuid not null references public.arx_profiles (id) on delete cascade,
  score smallint not null check (score between 0 and 300),
  updated_at timestamptz not null default now(),
  primary key (week, user_id)
);
create index if not exists arx_tourney_week on public.arx_tourney (week, score desc);
alter table public.arx_tourney enable row level security;
drop policy if exists "tournament is public" on public.arx_tourney;
create policy "tournament is public" on public.arx_tourney for select to anon, authenticated using (true);

-- Keeps the player's best score of this weekend (Bishkek time); outside the weekend it does nothing.
create or replace function public.arx_tourney_score(score integer) returns void language plpgsql security definer set search_path = public as $$
declare
  now_b timestamp := now() at time zone 'Asia/Bishkek';
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  if extract(isodow from now_b) < 6 or score not between 0 and 300 then return; end if;
  insert into arx_tourney (week, user_id, score) values (date_trunc('week', now_b)::date, auth.uid(), score)
  on conflict (week, user_id) do update set score = greatest(arx_tourney.score, excluded.score), updated_at = now();
end $$;
revoke all on function public.arx_tourney_score(integer) from public, anon;
grant execute on function public.arx_tourney_score(integer) to authenticated;
