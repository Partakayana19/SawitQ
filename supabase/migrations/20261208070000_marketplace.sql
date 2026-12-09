-- Marketplace roles, listings, and guarded order workflows.

alter type public.sawitq_user_role add value if not exists 'pabrik';
alter type public.sawitq_user_role add value if not exists 'lapak';

create or replace function public.handle_new_sawitq_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  requested_role text := coalesce(new.raw_user_meta_data ->> 'role', 'petani_mandiri');
begin
  if requested_role not in (
    'petani_mandiri', 'kelompok', 'kud', 'pekerja', 'pabrik', 'lapak'
  ) then
    raise exception 'Unsupported SawitQ signup role: %', requested_role;
  end if;

  insert into public.profiles (id, full_name, role, organization_name)
  values (
    new.id,
    left(coalesce(nullif(btrim(new.raw_user_meta_data ->> 'full_name'), ''), 'Pengguna'), 120),
    requested_role::public.sawitq_user_role,
    left(coalesce(btrim(new.raw_user_meta_data ->> 'organization_name'), ''), 160)
  );

  return new;
end;
$$;

revoke all on function public.handle_new_sawitq_user() from public, anon, authenticated;

create or replace function public.sawitq_current_role()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select profile.role::text
  from public.profiles as profile
  where profile.id = (select auth.uid())
$$;

revoke all on function public.sawitq_current_role() from public, anon;
grant execute on function public.sawitq_current_role() to authenticated;

create table public.products (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles (id) on delete restrict,
  name text not null check (char_length(btrim(name)) between 1 and 120),
  category text not null check (category in ('hasil_kebun', 'kebutuhan_kebun')),
  description text not null default '' check (char_length(description) <= 2000),
  unit text not null check (char_length(btrim(unit)) between 1 and 32),
  price numeric(14, 2) not null check (price > 0),
  stock numeric(14, 2) not null check (stock >= 0),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products (id) on delete restrict,
  buyer_id uuid not null references public.profiles (id) on delete restrict,
  seller_id uuid not null references public.profiles (id) on delete restrict,
  quantity numeric(14, 2) not null check (quantity > 0),
  unit_price numeric(14, 2) not null check (unit_price > 0),
  total numeric(28, 2) generated always as (quantity * unit_price) stored,
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'rejected', 'completed', 'cancelled')),
  note text not null default '' check (char_length(note) <= 1000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (buyer_id <> seller_id)
);

create index products_active_category_created_idx
  on public.products (category, created_at desc) where active;
create index products_seller_created_idx on public.products (seller_id, created_at desc);
create index orders_buyer_created_idx on public.orders (buyer_id, created_at desc);
create index orders_seller_created_idx on public.orders (seller_id, created_at desc);
create index orders_product_idx on public.orders (product_id);

create or replace function public.set_marketplace_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger set_products_updated_at
  before update on public.products
  for each row execute function public.set_marketplace_updated_at();
create trigger set_orders_updated_at
  before update on public.orders
  for each row execute function public.set_marketplace_updated_at();

alter table public.products enable row level security;
alter table public.orders enable row level security;

revoke all on table public.products, public.orders from anon, authenticated;
grant select, insert, update, delete on table public.products to authenticated;
grant select on table public.orders to authenticated;

create policy "Authenticated users browse active products and sellers see own listings"
  on public.products for select to authenticated
  using (active or seller_id = (select auth.uid()));

create policy "Order participants can view their ordered products"
  on public.products for select to authenticated
  using (
    exists (
      select 1
      from public.orders as marketplace_order
      where marketplace_order.product_id = products.id
        and (marketplace_order.buyer_id = (select auth.uid())
          or marketplace_order.seller_id = (select auth.uid()))
    )
  );

create policy "Seller roles create their own products"
  on public.products for insert to authenticated
  with check (
    seller_id = (select auth.uid())
    and (select public.sawitq_current_role()) in ('petani_mandiri', 'kelompok', 'kud')
  );

create policy "Seller roles update their own products"
  on public.products for update to authenticated
  using (
    seller_id = (select auth.uid())
    and (select public.sawitq_current_role()) in ('petani_mandiri', 'kelompok', 'kud')
  )
  with check (
    seller_id = (select auth.uid())
    and (select public.sawitq_current_role()) in ('petani_mandiri', 'kelompok', 'kud')
  );

create policy "Seller roles delete their own products"
  on public.products for delete to authenticated
  using (
    seller_id = (select auth.uid())
    and (select public.sawitq_current_role()) in ('petani_mandiri', 'kelompok', 'kud')
  );

create policy "Order participants can read their orders"
  on public.orders for select to authenticated
  using (buyer_id = (select auth.uid()) or seller_id = (select auth.uid()));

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
  current_role text;
  listing public.products%rowtype;
  created_order_id uuid;
begin
  if current_user_id is null then
    raise exception 'Authentication required';
  end if;
  select public.sawitq_current_role() into current_role;
  if current_role is null or current_role not in (
    'petani_mandiri', 'kelompok', 'kud', 'pabrik', 'lapak'
  ) then
    raise exception 'This role cannot place marketplace orders';
  end if;
  if p_quantity is null or p_quantity <= 0 or p_note is null or char_length(p_note) > 1000 then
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

  insert into public.orders (product_id, buyer_id, seller_id, quantity, unit_price, note)
  values (listing.id, current_user_id, listing.seller_id, p_quantity, listing.price, btrim(p_note))
  returning id into created_order_id;
  return created_order_id;
end;
$$;

create or replace function public.marketplace_set_order_status(
  p_order_id uuid,
  p_status text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  current_order public.orders%rowtype;
begin
  if current_user_id is null then
    raise exception 'Authentication required';
  end if;
  select * into current_order
  from public.orders
  where id = p_order_id
  for update;
  if not found then
    raise exception 'Order not found';
  end if;

  if p_status = 'accepted' or p_status = 'rejected' then
    if current_order.seller_id <> current_user_id or current_order.status <> 'pending' then
      raise exception 'Only the seller can decide a pending order';
    end if;
    if p_status = 'accepted' then
      update public.products
      set stock = stock - current_order.quantity
      where id = current_order.product_id and stock >= current_order.quantity;
      if not found then
        raise exception 'Insufficient stock to accept this order';
      end if;
    end if;
  elsif p_status = 'completed' then
    if current_order.seller_id <> current_user_id or current_order.status <> 'accepted' then
      raise exception 'Only the seller can complete an accepted order';
    end if;
  elsif p_status = 'cancelled' then
    if current_order.buyer_id <> current_user_id or current_order.status <> 'pending' then
      raise exception 'Only the buyer can cancel a pending order';
    end if;
  else
    raise exception 'Unsupported order status';
  end if;

  update public.orders set status = p_status where id = current_order.id;
end;
$$;

revoke all on function public.marketplace_place_order(uuid, numeric, text) from public, anon;
revoke all on function public.marketplace_set_order_status(uuid, text) from public, anon;
grant execute on function public.marketplace_place_order(uuid, numeric, text) to authenticated;
grant execute on function public.marketplace_set_order_status(uuid, text) to authenticated;

comment on table public.products is 'Active marketplace listings; seller ownership is enforced by RLS.';
comment on table public.orders is 'Marketplace orders; order creation and state changes are restricted to security-definer RPCs.';
