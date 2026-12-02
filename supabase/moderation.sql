-- Queen of the Park – name filter (run once in Supabase → SQL Editor; safe to run again)
-- Words live in a table, so you can add more later in Table Editor → bad_words (no code change needed).
-- exact=false: blocked anywhere inside the name; exact=true: only as a whole word (so CLASS or GRAPE stay fine).
create table if not exists public.bad_words (word text primary key, exact boolean not null default false);
alter table public.bad_words enable row level security; -- nobody can read or change it from the game
insert into public.bad_words (word, exact) values
  ('FUCK', false),
  ('FUK', false),
  ('FCK', false),
  ('FVCK', false),
  ('SHIT', false),
  ('CUNT', false),
  ('BITCH', false),
  ('DICK', false),
  ('PUSSY', false),
  ('WHORE', false),
  ('SLUT', false),
  ('NIGG', false),
  ('FAGGOT', false),
  ('RAPIST', false),
  ('PENIS', false),
  ('VAGINA', false),
  ('PORN', false),
  ('NAZI', false),
  ('HITLER', false),
  ('PEDOF', false),
  ('PEDOPH', false),
  ('ASSHOLE', false),
  ('DILDO', false),
  ('BOOB', false),
  ('WANK', false),
  ('TWAT', false),
  ('RETARD', false),
  ('BASTARD', false),
  ('MOTHERF', false),
  ('JIZZ', false),
  ('BLOWJOB', false),
  ('KURVA', false),
  ('KURWA', false),
  ('PICUS', false),
  ('PICOV', false),
  ('KOKOT', false),
  ('CURAK', false),
  ('CURACI', false),
  ('ZMRD', false),
  ('MRDA', false),
  ('MRDK', false),
  ('PRDEL', false),
  ('SRACK', false),
  ('CHCANK', false),
  ('DEBIL', false),
  ('KRETEN', false),
  ('BUZNA', false),
  ('BUZERANT', false),
  ('TEPLOUS', false),
  ('CIKAN', false),
  ('NEGR', false),
  ('JEBA', false),
  ('JEBE', false),
  ('JEBN', false),
  ('SUKAT', false),
  ('SUKAN', false),
  ('ZKURV', false),
  ('PRCAT', false),
  ('PRCAN', false),
  ('CUBKA', false),
  ('KUNDA', false),
  ('HOVADO', false),
  ('SIEG', false),
  ('ASS', true),
  ('COCK', true),
  ('FAG', true),
  ('RAPE', true),
  ('CUM', true),
  ('SEX', true),
  ('ANAL', true),
  ('TITS', true),
  ('NIGA', true),
  ('PICA', true),
  ('PICO', true),
  ('SRAC', true),
  ('SS', true),
  ('KKK', true),
  ('HAJL', true),
  ('JEBAT', true),
  ('PEDO', true),
  ('HEIL', true)
on conflict (word) do nothing;

-- true if the name contains a blocked word (also catches F.U.C.K, FU CK, SH1T, 5H1T, FUUUCK …)
create or replace function public.is_bad_name(p_name text)
returns boolean language sql stable security definer set search_path = public as $$
  with n as (select translate(upper(p_name), '0134578$@', 'OIEASTBSA') as t),
  w as (select regexp_replace(t, '[^A-Z]', '', 'g') as joined, regexp_split_to_array(regexp_replace(t, '[^A-Z ]', ' ', 'g'), ' +') as parts from n)
  select exists (
    select 1 from bad_words b, w
    where (not b.exact and (position(b.word in w.joined) > 0
                           or position(b.word in regexp_replace(w.joined, '(.)\1+', '\1', 'g')) > 0))
       or (b.exact and (b.word = any(w.parts) or w.joined = b.word)));
$$;
revoke all on function public.is_bad_name(text) from public;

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
  if public.is_bad_name(n) then
    raise exception 'rude name';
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


-- clean up anything rude that is already on the board
delete from public.scores where public.is_bad_name(name);
