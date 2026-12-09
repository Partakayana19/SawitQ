-- Shared TBS price board. Owner is an internal role and is not accepted by public signup.

alter type public.sawitq_user_role add value if not exists 'owner';

create table if not exists public.tbs_prices (
  id uuid primary key default gen_random_uuid(),
  source text not null check (source in ('pabrik', 'lapak', 'disbun')),
  publisher_id uuid not null references public.profiles (id) on delete restrict,
  price_per_kg numeric(14, 2) not null check (price_per_kg > 0),
  region text not null check (char_length(btrim(region)) between 1 and 120),
  effective_date date not null default current_date,
  note text not null default '' check (char_length(note) <= 500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists tbs_prices_latest_idx
  on public.tbs_prices (source, effective_date desc, created_at desc);
create index if not exists tbs_prices_publisher_idx
  on public.tbs_prices (publisher_id, created_at desc);

drop trigger if exists set_tbs_prices_updated_at on public.tbs_prices;
create trigger set_tbs_prices_updated_at
  before update on public.tbs_prices
  for each row execute function public.set_marketplace_updated_at();

alter table public.tbs_prices enable row level security;
revoke all on table public.tbs_prices from anon, authenticated;
grant select, insert, update, delete on table public.tbs_prices to authenticated;

drop policy if exists "Authenticated users can view TBS prices" on public.tbs_prices;
create policy "Authenticated users can view TBS prices"
  on public.tbs_prices for select to authenticated
  using (true);

drop policy if exists "Pabrik can publish their own TBS prices" on public.tbs_prices;
create policy "Pabrik can publish their own TBS prices"
  on public.tbs_prices for insert to authenticated
  with check (
    publisher_id = (select auth.uid())
    and source = 'pabrik'
    and (select public.sawitq_current_role()) = 'pabrik'
  );

drop policy if exists "Lapak can publish their own TBS prices" on public.tbs_prices;
create policy "Lapak can publish their own TBS prices"
  on public.tbs_prices for insert to authenticated
  with check (
    publisher_id = (select auth.uid())
    and source = 'lapak'
    and (select public.sawitq_current_role()) = 'lapak'
  );

drop policy if exists "Owner can publish DISBUN TBS prices" on public.tbs_prices;
create policy "Owner can publish DISBUN TBS prices"
  on public.tbs_prices for insert to authenticated
  with check (
    publisher_id = (select auth.uid())
    and source = 'disbun'
    and (select public.sawitq_current_role()) = 'owner'
  );

drop policy if exists "Publishers can edit their own source prices" on public.tbs_prices;
create policy "Publishers can edit their own source prices"
  on public.tbs_prices for update to authenticated
  using (
    publisher_id = (select auth.uid())
    and (
      (source = 'pabrik' and (select public.sawitq_current_role()) = 'pabrik')
      or (source = 'lapak' and (select public.sawitq_current_role()) = 'lapak')
      or (source = 'disbun' and (select public.sawitq_current_role()) = 'owner')
    )
  )
  with check (
    publisher_id = (select auth.uid())
    and (
      (source = 'pabrik' and (select public.sawitq_current_role()) = 'pabrik')
      or (source = 'lapak' and (select public.sawitq_current_role()) = 'lapak')
      or (source = 'disbun' and (select public.sawitq_current_role()) = 'owner')
    )
  );

drop policy if exists "Publishers can delete their own source prices" on public.tbs_prices;
create policy "Publishers can delete their own source prices"
  on public.tbs_prices for delete to authenticated
  using (
    publisher_id = (select auth.uid())
    and (
      (source = 'pabrik' and (select public.sawitq_current_role()) = 'pabrik')
      or (source = 'lapak' and (select public.sawitq_current_role()) = 'lapak')
      or (source = 'disbun' and (select public.sawitq_current_role()) = 'owner')
    )
  );

comment on table public.tbs_prices is
  'Published TBS prices from Pabrik, Lapak, and owner-managed DISBUN entries; readable by authenticated accounts.';
