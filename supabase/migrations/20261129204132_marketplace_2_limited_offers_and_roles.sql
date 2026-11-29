alter table public.seasonal_bundles
  add column if not exists sale_price bigint,
  add column if not exists sale_starts_at timestamptz,
  add column if not exists sale_ends_at timestamptz;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'seasonal_bundles_sale_price_check'
      and conrelid = 'public.seasonal_bundles'::regclass
  ) then
    alter table public.seasonal_bundles
      add constraint seasonal_bundles_sale_price_check
      check (sale_price is null or (sale_price >= 0 and sale_price < pack_price));
  end if;
end $$;

create or replace function public.delubux_buy_role(p_role text)
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  uid uuid := auth.uid();
  existing_base_role text;
  new_balance bigint;
  owned_roles text[];
  best_role text;
  role_cost bigint;
  role_reason text;
begin
  if uid is null then raise exception 'Sign in to purchase a role.'; end if;

  role_cost := case p_role
    when 'bugtester' then 30
    when 'spender' then 300
    when 'big_spender' then 1000
    else null
  end;
  if role_cost is null then
    raise exception 'That role is not available for purchase. Publisher can only be gifted by an Admin.';
  end if;

  select role into existing_base_role from public.user_roles where user_id = uid;
  if existing_base_role = 'admin' then
    raise exception 'Admin accounts cannot purchase marketplace roles.';
  end if;
  if exists(select 1 from public.user_role_ownership where user_id = uid and role = p_role) then
    raise exception 'You already own this role.';
  end if;

  update public.delubux_wallets
     set balance = balance - role_cost, updated_at = now()
   where user_id = uid and balance >= role_cost
   returning balance into new_balance;
  if new_balance is null then
    raise exception 'Not enough Delubux. You need %.', role_cost;
  end if;

  insert into public.user_role_ownership(user_id, role) values(uid, p_role);

  role_reason := case p_role
    when 'bugtester' then 'Purchased Bugtester role'
    when 'spender' then 'Purchased Spender role'
    else 'Purchased Big Spender role'
  end;
  insert into public.delubux_transactions(user_id, amount, reason)
  values(uid, -role_cost, role_reason);

  select coalesce(array_agg(role order by role), array[]::text[])
    into owned_roles
    from public.user_role_ownership where user_id = uid;

  best_role := case
    when existing_base_role = 'admin' then 'admin'
    when 'publisher' = any(owned_roles) then 'publisher'
    when 'bugtester' = any(owned_roles) then 'bugtester'
    else 'user'
  end;

  return jsonb_build_object(
    'ok', true, 'role', p_role, 'roles', to_jsonb(owned_roles),
    'best_role', best_role, 'cost', role_cost, 'balance', new_balance
  );
end;
$function$;

create or replace function public.delubux_purchase_seasonal_bundle(
  p_bundle_id uuid,
  p_recipient_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_actor uuid := auth.uid();
  v_recipient uuid;
  v_bundle public.seasonal_bundles%rowtype;
  v_balance bigint;
  v_base_cost bigint;
  v_cost bigint;
  v_sale_active boolean;
begin
  if v_actor is null then raise exception 'Sign in to purchase a seasonal bundle.'; end if;
  v_recipient := coalesce(p_recipient_id, v_actor);
  if p_recipient_id = v_actor then raise exception 'You cannot gift a bundle to yourself.'; end if;

  select * into v_bundle
    from public.seasonal_bundles
   where id = p_bundle_id and is_published = true;
  if not found then raise exception 'Seasonal bundle not found.'; end if;

  if exists (
    select 1 from public.seasonal_bundle_ownership
    where user_id = v_recipient and bundle_id = p_bundle_id
  ) then
    raise exception 'That user already owns this bundle.';
  end if;

  v_sale_active := v_bundle.sale_price is not null
    and (v_bundle.sale_starts_at is null or v_bundle.sale_starts_at <= now())
    and (v_bundle.sale_ends_at is null or v_bundle.sale_ends_at > now());
  v_base_cost := case when v_sale_active then v_bundle.sale_price else v_bundle.pack_price end;
  v_cost := case when p_recipient_id is null then v_base_cost else floor(v_base_cost * 0.85)::bigint end;

  insert into public.delubux_wallets(user_id, balance)
  values(v_actor, 0) on conflict(user_id) do nothing;
  select balance into v_balance
    from public.delubux_wallets where user_id = v_actor for update;
  if v_balance < v_cost then raise exception 'Not enough Delubux. You need %.', v_cost; end if;

  update public.delubux_wallets
     set balance = balance - v_cost, updated_at = now()
   where user_id = v_actor returning balance into v_balance;

  insert into public.seasonal_bundle_ownership(user_id, bundle_id, acquired_via)
  values(v_recipient, p_bundle_id, case when p_recipient_id is null then 'purchase' else 'gift' end);

  insert into public.delubux_transactions(user_id, amount, reason)
  values(
    v_actor,
    -v_cost,
    case when p_recipient_id is null then 'Seasonal bundle purchase: ' else 'Seasonal bundle gift: ' end || v_bundle.pack_name
  );

  return jsonb_build_object(
    'ok', true, 'balance', v_balance, 'cost', v_cost,
    'base_price', v_bundle.pack_price, 'sale_active', v_sale_active,
    'recipient_id', v_recipient
  );
end;
$function$;
