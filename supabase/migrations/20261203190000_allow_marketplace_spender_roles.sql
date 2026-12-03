-- Allow the Marketplace role purchase RPC to store all purchasable roles.
alter table public.user_role_ownership
  drop constraint if exists user_role_ownership_role_check;

alter table public.user_role_ownership
  add constraint user_role_ownership_role_check
  check (role = any (array[
    'publisher'::text,
    'bugtester'::text,
    'spender'::text,
    'big_spender'::text
  ]));
