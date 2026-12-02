-- Queen of the Park – online leaderboard (Supabase / Postgres)
-- Paste the whole file into Supabase → SQL Editor → Run.

create table if not exists public.scores (
  id         bigint generated always as identity primary key,
  name       text not null check (char_length(name) between 1 and 12),
  score      integer not null check (score between 0 and 100000000),
  laps       integer not null default 0 check (laps between 0 and 5000),
  seconds    integer not null default 0 check (seconds between 0 and 200),
  created_at timestamptz not null default now()
);
create index if not exists scores_score_idx on public.scores (score desc);

-- Row level security: nobody writes to the table directly, everyone may read.
alter table public.scores enable row level security;
drop policy if exists "anyone can read scores" on public.scores;
create policy "anyone can read scores" on public.scores for select to anon, authenticated using (true);

-- Saving a score goes only through this function, which rejects implausible results
-- (basic anti-cheat; a determined cheater can still fake requests, this just filters the obvious ones).
create or replace function public.submit_score(p_name text, p_score integer, p_laps integer, p_seconds integer)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  n text := upper(trim(p_name));
begin
  if n is null or char_length(n) not between 1 and 12 or n !~ '^[A-Z0-9 _.\-]+$' then
    raise exception 'bad name';
  end if;
  -- a round starts at 40 s, laps add time, capped at 2 minutes (a little slack on top)
  if p_seconds < 20 or p_seconds > 130 then
    raise exception 'bad time';
  end if;
  -- you can't lap more than a few dogs per second
  if p_laps < 0 or p_laps > p_seconds * 4 then
    raise exception 'bad laps';
  end if;
  -- generous ceiling per lap (multipliers, joy ×5, tricks, groups)
  if p_score < 0 or p_score > 100000000 or p_score > 50000 + p_laps * 100000 then
    raise exception 'bad score';
  end if;
  -- one score per name every 20 s
  if exists (select 1 from scores where name = n and created_at > now() - interval '20 seconds') then
    raise exception 'too fast';
  end if;
  insert into scores (name, score, laps, seconds) values (n, p_score, p_laps, p_seconds);
end;
$$;
revoke all on function public.submit_score(text, integer, integer, integer) from public;
grant execute on function public.submit_score(text, integer, integer, integer) to anon, authenticated;

-- Top N players, each name only with its best score.
create or replace function public.top_scores(p_limit integer default 10)
returns table (name text, score integer)
language sql
stable
security definer
set search_path = public
as $$
  select name, max(score)::integer as score
  from scores
  group by name
  order by score desc
  limit least(greatest(p_limit, 1), 100);
$$;
grant execute on function public.top_scores(integer) to anon, authenticated;
