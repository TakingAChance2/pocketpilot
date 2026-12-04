-- Pocket Arcade shared database setup
-- Create a NEW Supabase project for Pocket Arcade. Do not use any other app's project.
-- In Supabase Auth settings, enable Anonymous sign-ins before testing.

create table if not exists public.arcade_players (
  id uuid primary key references auth.users(id) on delete cascade,
  nickname text not null check (char_length(nickname) between 1 and 18),
  created_at timestamptz not null default now()
);

create table if not exists public.arcade_scores (
  id bigint generated always as identity primary key,
  player_id uuid not null references public.arcade_players(id) on delete cascade,
  game text not null check (game in ('reaction-rush','whack-attack','great-escape')),
  score numeric not null check (score >= 0 and score <= 1000000),
  created_at timestamptz not null default now()
);

create table if not exists public.arcade_challenges (
  id uuid primary key default gen_random_uuid(),
  game text not null check (game in ('reaction-rush','whack-attack','great-escape')),
  challenger_id uuid not null references public.arcade_players(id) on delete cascade,
  challenger_score numeric not null check (challenger_score >= 0 and challenger_score <= 1000000),
  invite_code text not null unique default encode(gen_random_bytes(6), 'hex'),
  opponent_id uuid references public.arcade_players(id) on delete set null,
  opponent_score numeric check (opponent_score is null or (opponent_score >= 0 and opponent_score <= 1000000)),
  status text not null default 'open' check (status in ('open','completed')),
  created_at timestamptz not null default now()
);

alter table public.arcade_players enable row level security;
alter table public.arcade_scores enable row level security;
alter table public.arcade_challenges enable row level security;

drop policy if exists "Players are publicly readable" on public.arcade_players;
create policy "Players are publicly readable" on public.arcade_players for select using (true);
drop policy if exists "Players can create their own profile" on public.arcade_players;
create policy "Players can create their own profile" on public.arcade_players for insert to authenticated with check (auth.uid() = id);
drop policy if exists "Players can update their own profile" on public.arcade_players;
create policy "Players can update their own profile" on public.arcade_players for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

drop policy if exists "Scores are publicly readable" on public.arcade_scores;
create policy "Scores are publicly readable" on public.arcade_scores for select using (true);
drop policy if exists "Players can submit their own scores" on public.arcade_scores;
create policy "Players can submit their own scores" on public.arcade_scores for insert to authenticated with check (auth.uid() = player_id);

drop policy if exists "Challenges are publicly readable" on public.arcade_challenges;
create policy "Challenges are publicly readable" on public.arcade_challenges for select using (true);
drop policy if exists "Players can create challenges" on public.arcade_challenges;
create policy "Players can create challenges" on public.arcade_challenges for insert to authenticated with check (auth.uid() = challenger_id);
drop policy if exists "Players can accept open challenges" on public.arcade_challenges;
create policy "Players can accept open challenges" on public.arcade_challenges for update to authenticated using (status = 'open' and opponent_id is null) with check (auth.uid() = opponent_id and status = 'completed');

grant select, insert, update on public.arcade_players to authenticated;
grant select, insert on public.arcade_scores to authenticated;
grant select, insert, update on public.arcade_challenges to authenticated;
grant usage, select on sequence public.arcade_scores_id_seq to authenticated;

do $$ begin
  alter publication supabase_realtime add table public.arcade_scores;
exception when duplicate_object then null;
when undefined_object then null;
end $$;
