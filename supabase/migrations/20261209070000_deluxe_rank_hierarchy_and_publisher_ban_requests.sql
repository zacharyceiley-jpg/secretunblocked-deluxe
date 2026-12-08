-- Deluxe rank hierarchy and permission update.
-- Publisher remains a special report-only role; only OG, Bug Hunter and Admin can manage games.

alter table public.user_role_ownership
  drop constraint if exists user_role_ownership_role_check;
alter table public.user_role_ownership
  add constraint user_role_ownership_role_check
  check (role = any (array[
    'publisher'::text,
    'bugtester'::text,
    'spender'::text,
    'big_spender'::text,
    'og'::text,
    'bug_hunter'::text
  ]));

create or replace function public.has_game_creation_role()
returns boolean
language sql
stable
security invoker
set search_path = public, pg_temp
as $$
  select auth.uid() is not null
    and exists (
      select 1 from public.user_role_ownership
      where user_id = (select auth.uid())
        and role in ('og', 'bug_hunter')
    );
$$;
revoke all on function public.has_game_creation_role() from public, anon;
grant execute on function public.has_game_creation_role() to authenticated;

drop policy if exists games_insert_publisher_admin on public.games;
drop policy if exists games_insert_og_bug_hunter_admin on public.games;
create policy games_insert_og_bug_hunter_admin on public.games
for insert to authenticated
with check (
  creator_id = (select auth.uid())
  and not public.is_user_banned()
  and (public.is_admin() or public.has_game_creation_role())
);

drop policy if exists games_update_owner_admin on public.games;
create policy games_update_creator_rank_admin on public.games
for update to authenticated
using (
  (creator_id = (select auth.uid()) and not public.is_user_banned() and public.has_game_creation_role())
  or public.is_admin()
)
with check (
  (creator_id = (select auth.uid()) and not public.is_user_banned() and public.has_game_creation_role())
  or public.is_admin()
);

drop policy if exists games_delete_owner_admin on public.games;
create policy games_delete_creator_rank_admin on public.games
for delete to authenticated
using (
  (creator_id = (select auth.uid()) and not public.is_user_banned() and public.has_game_creation_role())
  or public.is_admin()
);

drop policy if exists user_role_ownership_admin_gift_publisher on public.user_role_ownership;
drop policy if exists user_role_ownership_admin_gift_special_roles on public.user_role_ownership;
create policy user_role_ownership_admin_gift_special_roles on public.user_role_ownership
for insert to authenticated
with check (
  public.is_admin() and role in ('publisher', 'og', 'bug_hunter')
);

drop policy if exists user_reports_submit_own on public.user_reports;
create policy user_reports_submit_own on public.user_reports
for insert to authenticated
with check (
  reporter_id = (select auth.uid())
  and reporter_id <> reported_user_id
  and (reason not like 'BAN REQUEST:%' or public.has_publisher_role())
);
