-- Public Deluxe profiles display earned badge icons, so signed-in members
-- need read access to badge ownership rows for any profile.
drop policy if exists user_badges_read_all_profiles on public.user_badges;
create policy user_badges_read_all_profiles
on public.user_badges
for select
to authenticated
using (true);
