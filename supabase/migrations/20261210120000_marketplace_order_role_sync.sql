-- Repair marketplace orders when client and server role labels have drifted.
-- Any authenticated account with a SawitQ profile may buy. Product activity,
-- stock, authentication, and self-order checks remain enforced below.
-- Safe to apply after marketplace.sql; it does not recreate or alter tables.

create or replace function public.marketplace_place_order(
  p_product_id uuid,
  p_quantity numeric,
  p_note text default ''
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  listing public.products%rowtype;
  created_order_id uuid;
begin
  if current_user_id is null then
    raise exception 'Authentication required';
  end if;

  -- Require a real SawitQ profile, but do not compare role labels here.
  -- The app already controls which roles see buyer actions; keeping this RPC
  -- role-independent prevents stale role-helper mismatches from blocking buyers.
  perform 1
  from public.profiles as profile
  where profile.id = current_user_id;
  if not found then
    raise exception 'SawitQ profile is required to place marketplace orders';
  end if;
  if p_quantity is null or p_quantity <= 0 or p_note is null
     or char_length(p_note) > 1000 then
    raise exception 'Invalid order quantity or note';
  end if;

  select * into listing
  from public.products
  where id = p_product_id and active
  for share;
  if not found then
    raise exception 'Product is unavailable';
  end if;
  if listing.seller_id = current_user_id then
    raise exception 'You cannot order your own product';
  end if;
  if listing.stock < p_quantity then
    raise exception 'Insufficient stock';
  end if;

  insert into public.orders (
    product_id, buyer_id, seller_id, quantity, unit_price, note
  )
  values (
    listing.id, current_user_id, listing.seller_id,
    p_quantity, listing.price, btrim(p_note)
  )
  returning id into created_order_id;

  return created_order_id;
end;
$$;

revoke all on function public.marketplace_place_order(uuid, numeric, text)
  from public, anon;
grant execute on function public.marketplace_place_order(uuid, numeric, text)
  to authenticated;
