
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
    raise exception 'That role is not available for purchase. Publisher, OG and Bug Hunter can only be gifted by an Admin.';
  end if;

  select role into existing_base_role from public.user_roles where user_id = uid;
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
    when 'bug_hunter' = any(owned_roles) then 'bug_hunter'
    when 'og' = any(owned_roles) then 'og'
    when 'big_spender' = any(owned_roles) then 'big_spender'
    when 'spender' = any(owned_roles) then 'spender'
    when 'bugtester' = any(owned_roles) then 'bugtester'
    when 'publisher' = any(owned_roles) then 'publisher'
    else 'user'
  end;

  return jsonb_build_object(
    'ok', true, 'role', p_role, 'roles', to_jsonb(owned_roles),
    'best_role', best_role, 'cost', role_cost, 'balance', new_balance
  );
end;
$function$;
