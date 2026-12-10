-- Let a seller see only the buyer contact details attached to their own orders.
-- Profile table RLS remains private to each profile owner.

create or replace function public.marketplace_seller_buyer_contacts()
returns table (
  buyer_id uuid,
  full_name text,
  organization_name text,
  phone text
)
language sql
stable
security definer
set search_path = ''
as $$
  select distinct
    buyer.id,
    buyer.full_name,
    buyer.organization_name,
    buyer.phone
  from public.orders as marketplace_order
  join public.profiles as buyer
    on buyer.id = marketplace_order.buyer_id
  where marketplace_order.seller_id = (select auth.uid())
    and (select auth.uid()) is not null;
$$;

revoke all on function public.marketplace_seller_buyer_contacts()
  from public, anon, authenticated;
grant execute on function public.marketplace_seller_buyer_contacts()
  to authenticated;

comment on function public.marketplace_seller_buyer_contacts() is
  'Returns buyer contact fields only to a seller with an order from that buyer.';
