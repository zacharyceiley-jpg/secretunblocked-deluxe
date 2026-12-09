-- Deluxe annual voting hub
create table if not exists public.deluxe_vote_events (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text not null default '',
  opens_at timestamptz not null,
  closes_at timestamptz not null,
  status text not null default 'draft' check (status in ('draft','open','closed','results')),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  check (closes_at > opens_at)
);
create table if not exists public.deluxe_vote_categories (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.deluxe_vote_events(id) on delete cascade,
  title text not null,
  sort_order int not null default 0,
  unique(event_id, title)
);
create table if not exists public.deluxe_vote_nominees (
  id uuid primary key default gen_random_uuid(),
  category_id uuid not null references public.deluxe_vote_categories(id) on delete cascade,
  name text not null,
  image_url text not null,
  description text not null default '',
  sort_order int not null default 0
);
create table if not exists public.deluxe_votes (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.deluxe_vote_events(id) on delete cascade,
  category_id uuid not null references public.deluxe_vote_categories(id) on delete cascade,
  nominee_id uuid not null references public.deluxe_vote_nominees(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique(event_id, category_id, user_id)
);
create index if not exists deluxe_votes_event_category_idx on public.deluxe_votes(event_id, category_id);
alter table public.deluxe_vote_events enable row level security;
alter table public.deluxe_vote_categories enable row level security;
alter table public.deluxe_vote_nominees enable row level security;
alter table public.deluxe_votes enable row level security;
grant select on public.deluxe_vote_events,public.deluxe_vote_categories,public.deluxe_vote_nominees to anon,authenticated;
grant insert,update,delete on public.deluxe_vote_events,public.deluxe_vote_categories,public.deluxe_vote_nominees to authenticated;
grant select,insert on public.deluxe_votes to authenticated;

drop policy if exists "Voting events visible" on public.deluxe_vote_events;
create policy "Voting events visible" on public.deluxe_vote_events for select to anon, authenticated using (status <> 'draft' or public.is_admin());
drop policy if exists "Voting categories visible" on public.deluxe_vote_categories;
create policy "Voting categories visible" on public.deluxe_vote_categories for select to anon, authenticated using (exists(select 1 from public.deluxe_vote_events e where e.id=event_id and (e.status <> 'draft' or public.is_admin())));
drop policy if exists "Voting nominees visible" on public.deluxe_vote_nominees;
create policy "Voting nominees visible" on public.deluxe_vote_nominees for select to anon, authenticated using (exists(select 1 from public.deluxe_vote_categories c join public.deluxe_vote_events e on e.id=c.event_id where c.id=category_id and (e.status <> 'draft' or public.is_admin())));
drop policy if exists "Admins manage voting events" on public.deluxe_vote_events;
create policy "Admins manage voting events" on public.deluxe_vote_events for all to authenticated using (public.is_admin()) with check (public.is_admin());
drop policy if exists "Admins manage voting categories" on public.deluxe_vote_categories;
create policy "Admins manage voting categories" on public.deluxe_vote_categories for all to authenticated using (public.is_admin()) with check (public.is_admin());
drop policy if exists "Admins manage voting nominees" on public.deluxe_vote_nominees;
create policy "Admins manage voting nominees" on public.deluxe_vote_nominees for all to authenticated using (public.is_admin()) with check (public.is_admin());
drop policy if exists "Users submit own votes" on public.deluxe_votes;
create policy "Users submit own votes" on public.deluxe_votes for insert to authenticated with check (user_id=(select auth.uid()));
drop policy if exists "Users read own votes" on public.deluxe_votes;
create policy "Users read own votes" on public.deluxe_votes for select to authenticated using (user_id=(select auth.uid()) or public.is_admin());

create or replace function public.submit_deluxe_annual_vote(p_event_id uuid, p_choices jsonb)
returns void language plpgsql security invoker set search_path=public,pg_temp as $
declare v_user uuid := auth.uid(); v_category record; v_choice_count int;
begin
  if v_user is null then raise exception 'Please sign in to vote.'; end if;
  if not exists(select 1 from public.deluxe_vote_events e where e.id=p_event_id and e.status='open' and now() >= e.opens_at and now() < e.closes_at) then
    raise exception 'Voting is not currently open.';
  end if;
  if jsonb_typeof(p_choices) <> 'array' then raise exception 'Invalid vote submission.'; end if;
  select count(*) into v_choice_count from jsonb_array_elements(p_choices);
  if v_choice_count <> (select count(*) from public.deluxe_vote_categories where event_id=p_event_id) then
    raise exception 'Please choose one nominee in every category.';
  end if;
  for v_category in select id from public.deluxe_vote_categories where event_id=p_event_id loop
    if (select count(*) from jsonb_array_elements(p_choices) x where x->>'category_id'=v_category.id::text) <> 1 then
      raise exception 'Choose exactly one nominee in each category.';
    end if;
    if not exists (
      select 1 from jsonb_array_elements(p_choices) x
      join public.deluxe_vote_nominees n on n.id=(x->>'nominee_id')::uuid and n.category_id=v_category.id
      where x->>'category_id'=v_category.id::text
    ) then raise exception 'One of the selected nominees is invalid.'; end if;
  end loop;
  insert into public.deluxe_votes(event_id,category_id,nominee_id,user_id)
  select p_event_id,(x->>'category_id')::uuid,(x->>'nominee_id')::uuid,v_user
  from jsonb_array_elements(p_choices) x;
exception when unique_violation then
  raise exception 'You have already submitted your vote for this event.';
end; $$;
revoke all on function public.submit_deluxe_annual_vote(uuid,jsonb) from public, anon;
grant execute on function public.submit_deluxe_annual_vote(uuid,jsonb) to authenticated;
