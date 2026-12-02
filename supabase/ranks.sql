-- Queen of the Park – full ranking (run once in Supabase → SQL Editor; safe to run again)
-- board(): the first up to 1000 players with their position, marking your own entry
-- player_rank(): where you stand, even if you're #347 of 1203

create or replace function public.top_scores(p_limit integer default 10)
returns table (name text, score integer)
language sql stable security definer set search_path = public as $$
  select (array_agg(name order by score desc))[1] as name, max(score)::integer as score
  from scores
  group by coalesce(player::text, 'name:' || name)
  order by score desc
  limit least(greatest(p_limit, 1), 1000);
$$;
grant execute on function public.top_scores(integer) to anon, authenticated;

create or replace function public.board(p_limit integer default 100, p_player uuid default null)
returns table (pos integer, name text, score integer, mine boolean)
language sql stable security definer set search_path = public as $$
  with best as (
    select (array_agg(name order by score desc))[1] as name, max(score)::integer as score,
           coalesce(bool_or(player = p_player), false) as mine
    from scores
    group by coalesce(player::text, 'name:' || name))
  select (row_number() over (order by score desc))::integer, name, score, mine
  from best order by score desc
  limit least(greatest(p_limit, 1), 1000);
$$;
grant execute on function public.board(integer, uuid) to anon, authenticated;

create or replace function public.player_rank(p_player uuid)
returns table (pos integer, total integer, best integer)
language sql stable security definer set search_path = public as $$
  with b as (select max(score) as score from scores group by coalesce(player::text, 'name:' || name)),
  me as (select max(score) as s from scores where player = p_player)
  select (select count(*) + 1 from b, me where b.score > me.s)::integer,
         (select count(*) from b)::integer,
         (select s from me)::integer;
$$;
grant execute on function public.player_rank(uuid) to anon, authenticated;
