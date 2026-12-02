-- Queen of the Park – one entry per player (run once in Supabase → SQL Editor; safe to run again)
-- Each game install (browser / phone) has a random secret player id. The board shows every player's best score,
-- so two people both called PIUS show up twice and nobody can hide someone else's score by using their name.
alter table public.scores add column if not exists player uuid;

drop function if exists public.submit_score(text, integer, integer, integer);
create or replace function public.submit_score(p_name text, p_score integer, p_laps integer, p_seconds integer, p_player uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  n text := upper(trim(p_name));
begin
  if p_player is null then
    raise exception 'no player';
  end if;
  if n is null or char_length(n) not between 1 and 12 or n !~ '^[A-Z0-9 _.\-]+$' then
    raise exception 'bad name';
  end if;
  if public.is_bad_name(n) then
    raise exception 'rude name';
  end if;
  -- a round starts at 40 s, laps add time, capped at 2 minutes (a little slack on top)
  if p_seconds < 20 or p_seconds > 130 then
    raise exception 'bad time';
  end if;
  if p_laps < 0 or p_laps > p_seconds * 4 then
    raise exception 'bad laps';
  end if;
  if p_score < 0 or p_score > 100000000 or p_score > 50000 + p_laps * 100000 then
    raise exception 'bad score';
  end if;
  -- one score per player every 20 s
  if exists (select 1 from scores where player = p_player and created_at > now() - interval '20 seconds') then
    raise exception 'too fast';
  end if;
  insert into scores (name, score, laps, seconds, player) values (n, p_score, p_laps, p_seconds, p_player);
end;
$$;
revoke all on function public.submit_score(text, integer, integer, integer, uuid) from public;
grant execute on function public.submit_score(text, integer, integer, integer, uuid) to anon, authenticated;

-- Top N: each player once, with their best score (old scores from before this change count per name)
create or replace function public.top_scores(p_limit integer default 10)
returns table (name text, score integer)
language sql
stable
security definer
set search_path = public
as $$
  select (array_agg(name order by score desc))[1] as name, max(score)::integer as score
  from scores
  group by coalesce(player::text, 'name:' || name)
  order by score desc
  limit least(greatest(p_limit, 1), 100);
$$;
grant execute on function public.top_scores(integer) to anon, authenticated;
