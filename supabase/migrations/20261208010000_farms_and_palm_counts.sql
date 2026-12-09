-- Farms managed by an individual farmer, farmer group, or KUD account.

create table public.farms (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 120),
  area_hectares numeric(12, 2) not null check (area_hectares > 0),
  address text not null check (char_length(btrim(address)) between 1 and 500),
  normal_count integer not null default 0 check (normal_count >= 0),
  abnormal_count integer not null default 0 check (abnormal_count >= 0),
  sisipan_count integer not null default 0 check (sisipan_count >= 0),
  sawit_jantan_count integer not null default 0 check (sawit_jantan_count >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.farms is
  'Farm records owned by a SawitQ profile. Palm counts are stored by condition/type.';
comment on column public.farms.area_hectares is
  'Farm area in hectares.';
comment on column public.farms.normal_count is
  'Count of normal productive oil palms.';
comment on column public.farms.abnormal_count is
  'Count of abnormal oil palms.';
comment on column public.farms.sisipan_count is
  'Count of replacement/inserted palms (sisipan).';
comment on column public.farms.sawit_jantan_count is
  'Count of male oil palms.';

create index farms_owner_created_idx
  on public.farms (owner_id, created_at desc);

alter table public.farms enable row level security;

revoke all on table public.farms from anon, authenticated;
grant select, insert, update, delete on table public.farms to authenticated;

create policy "Users can read their own farms"
  on public.farms
  for select
  to authenticated
  using (owner_id = (select auth.uid()));

create policy "Farm roles can create their own farms"
  on public.farms
  for insert
  to authenticated
  with check (
    owner_id = (select auth.uid())
    and exists (
      select 1
      from public.profiles as profile
      where profile.id = (select auth.uid())
        and profile.role in ('petani_mandiri', 'kelompok', 'kud')
    )
  );

create policy "Farm roles can update their own farms"
  on public.farms
  for update
  to authenticated
  using (
    owner_id = (select auth.uid())
    and exists (
      select 1
      from public.profiles as profile
      where profile.id = (select auth.uid())
        and profile.role in ('petani_mandiri', 'kelompok', 'kud')
    )
  )
  with check (
    owner_id = (select auth.uid())
    and exists (
      select 1
      from public.profiles as profile
      where profile.id = (select auth.uid())
        and profile.role in ('petani_mandiri', 'kelompok', 'kud')
    )
  );

create policy "Farm roles can delete their own farms"
  on public.farms
  for delete
  to authenticated
  using (
    owner_id = (select auth.uid())
    and exists (
      select 1
      from public.profiles as profile
      where profile.id = (select auth.uid())
        and profile.role in ('petani_mandiri', 'kelompok', 'kud')
    )
  );

create trigger set_farms_updated_at
  before update on public.farms
  for each row execute function public.set_sawitq_profile_updated_at();
