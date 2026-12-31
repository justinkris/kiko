-- World votes for Absurd Trolley Problems.
-- Paste this whole file into the Supabase SQL Editor and press Run. It is safe to run again.
-- It only keeps two numbers for each problem: no names and no info about players.

create table if not exists public.trolley_votes (
  problem text primary key,
  pulled  bigint not null default 0,
  stayed  bigint not null default 0
);

-- Nobody can touch the table directly. The game can only use the function below.
alter table public.trolley_votes enable row level security;
revoke all on public.trolley_votes from anon, authenticated;

-- Adds one vote (true = pulled the lever, false = did nothing) and gives back the totals.
-- With null it only gives back the totals.
create or replace function public.trolley_vote(p_problem text, p_pulled boolean default null)
returns json
language plpgsql
security definer
set search_path = ''
as $$
declare
  votes public.trolley_votes;
begin
  if p_problem is null or p_problem !~ '^[a-z0-9-]{1,80}$' then
    raise exception 'That is not a trolley problem';
  end if;

  if p_pulled is null then
    select * into votes from public.trolley_votes t where t.problem = p_problem;
  else
    -- Stops anyone from filling the table with junk
    if not exists (select 1 from public.trolley_votes t where t.problem = p_problem)
       and (select count(*) from public.trolley_votes) >= 500 then
      raise exception 'Too many problems';
    end if;

    insert into public.trolley_votes as t (problem, pulled, stayed)
    values (p_problem, p_pulled::int, (not p_pulled)::int)
    on conflict (problem) do update
      set pulled = t.pulled + excluded.pulled, stayed = t.stayed + excluded.stayed
    returning * into votes;
  end if;

  return json_build_object('pulled', coalesce(votes.pulled, 0), 'stayed', coalesce(votes.stayed, 0));
end;
$$;

revoke execute on function public.trolley_vote(text, boolean) from public;
grant execute on function public.trolley_vote(text, boolean) to anon, authenticated;
