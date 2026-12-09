-- Planting years, dated replanting records, farm care, and TBS harvest records.

alter table public.farms
  add column planting_year integer;

alter table public.farms
  add constraint farms_planting_year_range_check
  check (planting_year is null or planting_year between 1900 and 2200);

comment on column public.farms.planting_year is
  'First/main planting year. New farm creation requires this value; null is reserved for legacy rows until corrected.';

create or replace function public.validate_farm_planting_year()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.planting_year is not null
    and new.planting_year not between 1900 and extract(year from current_date)::integer + 1 then
    raise exception 'Invalid first planting year';
  end if;

  if new.planting_year is not null and exists (
    select 1 from public.farm_sisipan_batches as batch
    where batch.farm_id = new.id and batch.planted_year < new.planting_year
  ) then
    raise exception 'First planting year cannot be later than an existing sisipan year';
  end if;

  return new;
end;
$$;

-- Keep legacy sisipan totals intact; new yearly records increment/decrement the total.
create table public.farm_sisipan_batches (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms (id) on delete cascade,
  planted_year integer not null check (planted_year between 1900 and 2200),
  count integer not null check (count > 0),
  created_by uuid not null default auth.uid()
    references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now()
);

create trigger validate_farm_planting_year
  before update of planting_year on public.farms
  for each row execute function public.validate_farm_planting_year();

create index farm_sisipan_batches_farm_year_idx
  on public.farm_sisipan_batches (farm_id, planted_year desc);

alter table public.farm_sisipan_batches enable row level security;
revoke all on table public.farm_sisipan_batches from anon, authenticated;
grant select, insert, delete on table public.farm_sisipan_batches to authenticated;

create policy "Users can read sisipan batches for their farms"
  on public.farm_sisipan_batches
  for select
  to authenticated
  using (
    exists (
      select 1 from public.farms as farm
      where farm.id = farm_id and farm.owner_id = (select auth.uid())
    )
  );

create policy "Farm roles can add dated sisipan batches"
  on public.farm_sisipan_batches
  for insert
  to authenticated
  with check (
    created_by = (select auth.uid())
    and exists (
      select 1
      from public.farms as farm
      join public.profiles as profile on profile.id = farm.owner_id
      where farm.id = farm_id
        and farm.owner_id = (select auth.uid())
        and profile.role in ('petani_mandiri', 'kelompok', 'kud')
        and farm.planting_year is not null
        and planted_year >= farm.planting_year
        and planted_year <= extract(year from current_date)::integer + 1
    )
  );

create policy "Users can delete sisipan batches for their farms"
  on public.farm_sisipan_batches
  for delete
  to authenticated
  using (
    exists (
      select 1 from public.farms as farm
      where farm.id = farm_id and farm.owner_id = (select auth.uid())
    )
  );

create or replace function public.adjust_farm_sisipan_total()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    update public.farms
      set sisipan_count = sisipan_count + new.count
      where id = new.farm_id;
    return new;
  elsif tg_op = 'DELETE' then
    update public.farms
      set sisipan_count = greatest(sisipan_count - old.count, 0)
      where id = old.farm_id;
    return old;
  end if;
  return null;
end;
$$;

revoke all on function public.adjust_farm_sisipan_total() from public, anon, authenticated;
create trigger adjust_farm_sisipan_total
  after insert or delete on public.farm_sisipan_batches
  for each row execute function public.adjust_farm_sisipan_total();

-- New farms are created transactionally with any first sisipan cohort(s).
-- Direct INSERT on public.farms is revoked from app clients below.
create or replace function public.create_farm_with_sisipan(
  p_name text,
  p_area_hectares numeric,
  p_address text,
  p_planting_year integer,
  p_normal_count integer,
  p_abnormal_count integer,
  p_sawit_jantan_count integer,
  p_sisipan_batches jsonb default '[]'::jsonb
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  new_farm_id uuid;
  batch jsonb;
  batch_year integer;
  batch_count integer;
  batches jsonb := coalesce(p_sisipan_batches, '[]'::jsonb);
begin
  if current_user_id is null then
    raise exception 'Authentication required';
  end if;

  if not exists (
    select 1 from public.profiles as profile
    where profile.id = current_user_id
      and profile.role in ('petani_mandiri', 'kelompok', 'kud')
  ) then
    raise exception 'This account cannot create farms';
  end if;

  if char_length(btrim(coalesce(p_name, ''))) not between 1 and 120
    or char_length(btrim(coalesce(p_address, ''))) not between 1 and 500
    or p_area_hectares is null or p_area_hectares <= 0
    or p_planting_year is null
    or p_planting_year not between 1900 and extract(year from current_date)::integer + 1
    or coalesce(p_normal_count, -1) < 0
    or coalesce(p_abnormal_count, -1) < 0
    or coalesce(p_sawit_jantan_count, -1) < 0
    or jsonb_typeof(batches) <> 'array' then
    raise exception 'Invalid farm data';
  end if;

  insert into public.farms (
    owner_id, name, area_hectares, address, planting_year,
    normal_count, abnormal_count, sisipan_count, sawit_jantan_count
  ) values (
    current_user_id, btrim(p_name), p_area_hectares, btrim(p_address), p_planting_year,
    p_normal_count, p_abnormal_count, 0, p_sawit_jantan_count
  ) returning id into new_farm_id;

  for batch in select value from jsonb_array_elements(batches) as item(value)
  loop
    batch_year := nullif(batch ->> 'planted_year', '')::integer;
    batch_count := nullif(batch ->> 'count', '')::integer;
    if batch_year is null
      or batch_year < p_planting_year
      or batch_year > extract(year from current_date)::integer + 1
      or batch_count is null or batch_count <= 0 then
      raise exception 'Invalid sisipan planting year or count';
    end if;

    insert into public.farm_sisipan_batches (
      farm_id, planted_year, count, created_by
    ) values (
      new_farm_id, batch_year, batch_count, current_user_id
    );
  end loop;

  return new_farm_id;
end;
$$;

revoke all on function public.create_farm_with_sisipan(
  text, numeric, text, integer, integer, integer, integer, jsonb
) from public, anon;
grant execute on function public.create_farm_with_sisipan(
  text, numeric, text, integer, integer, integer, integer, jsonb
) to authenticated;

-- Farm totals are protected from arbitrary edits; sisipan_count is maintained by its trigger.
revoke insert, update on table public.farms from authenticated;
grant update (planting_year) on table public.farms to authenticated;

create type public.farm_care_activity_type as enum (
  'pemupukan',
  'penyemprotan',
  'kastrasi',
  'sanitasi'
);

create table public.farm_care_activities (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms (id) on delete cascade,
  activity_type public.farm_care_activity_type not null,
  activity_date date not null,
  status text not null default 'direncanakan'
    check (status in ('direncanakan', 'selesai')),
  product_name text check (product_name is null or char_length(product_name) <= 160),
  quantity numeric(12, 2) check (quantity is null or quantity > 0),
  unit text check (unit is null or char_length(unit) <= 32),
  cost numeric(14, 2) not null default 0 check (cost >= 0),
  notes text check (notes is null or char_length(notes) <= 1000),
  created_by uuid not null default auth.uid()
    references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now()
);

create index farm_care_activities_farm_date_idx
  on public.farm_care_activities (farm_id, activity_date desc);

alter table public.farm_care_activities enable row level security;
revoke all on table public.farm_care_activities from anon, authenticated;
grant select, insert, update, delete on table public.farm_care_activities to authenticated;

create policy "Users can read care activities for their farms"
  on public.farm_care_activities
  for select to authenticated
  using (exists (
    select 1 from public.farms as farm
    where farm.id = farm_id and farm.owner_id = (select auth.uid())
  ));
create policy "Users can create care activities for their farms"
  on public.farm_care_activities
  for insert to authenticated
  with check (
    created_by = (select auth.uid())
    and exists (
      select 1 from public.farms as farm
      where farm.id = farm_id and farm.owner_id = (select auth.uid())
    )
  );
create policy "Users can update care activities for their farms"
  on public.farm_care_activities
  for update to authenticated
  using (exists (
    select 1 from public.farms as farm
    where farm.id = farm_id and farm.owner_id = (select auth.uid())
  ))
  with check (exists (
    select 1 from public.farms as farm
    where farm.id = farm_id and farm.owner_id = (select auth.uid())
  ));
create policy "Users can delete care activities for their farms"
  on public.farm_care_activities
  for delete to authenticated
  using (exists (
    select 1 from public.farms as farm
    where farm.id = farm_id and farm.owner_id = (select auth.uid())
  ));

create type public.farm_harvest_method as enum (
  'timbang_tph',
  'bagi_rata',
  'bagi_tandan'
);

create table public.farm_harvest_records (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms (id) on delete cascade,
  harvest_date date not null default current_date,
  method public.farm_harvest_method not null,
  tph_name text check (tph_name is null or char_length(tph_name) <= 120),
  weight_kg numeric(12, 2) check (weight_kg is null or weight_kg > 0),
  bunch_count integer check (bunch_count is null or bunch_count > 0),
  share_count integer check (share_count is null or share_count > 0),
  notes text check (notes is null or char_length(notes) <= 1000),
  created_by uuid not null default auth.uid()
    references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint harvest_timbang_tph_fields_check check (
    method <> 'timbang_tph' or (tph_name is not null and weight_kg is not null)
  ),
  constraint harvest_bagi_rata_fields_check check (
    method <> 'bagi_rata' or (bunch_count is not null and share_count is not null)
  ),
  constraint harvest_bagi_tandan_fields_check check (
    method <> 'bagi_tandan' or bunch_count is not null
  )
);

create index farm_harvest_records_farm_date_idx
  on public.farm_harvest_records (farm_id, harvest_date desc);

alter table public.farm_harvest_records enable row level security;
revoke all on table public.farm_harvest_records from anon, authenticated;
grant select, insert, update, delete on table public.farm_harvest_records to authenticated;

create policy "Users can read harvest records for their farms"
  on public.farm_harvest_records
  for select to authenticated
  using (exists (
    select 1 from public.farms as farm
    where farm.id = farm_id and farm.owner_id = (select auth.uid())
  ));
create policy "Users can create harvest records for their farms"
  on public.farm_harvest_records
  for insert to authenticated
  with check (
    created_by = (select auth.uid())
    and exists (
      select 1 from public.farms as farm
      where farm.id = farm_id and farm.owner_id = (select auth.uid())
    )
  );
create policy "Users can update harvest records for their farms"
  on public.farm_harvest_records
  for update to authenticated
  using (exists (
    select 1 from public.farms as farm
    where farm.id = farm_id and farm.owner_id = (select auth.uid())
  ))
  with check (exists (
    select 1 from public.farms as farm
    where farm.id = farm_id and farm.owner_id = (select auth.uid())
  ));
create policy "Users can delete harvest records for their farms"
  on public.farm_harvest_records
  for delete to authenticated
  using (exists (
    select 1 from public.farms as farm
    where farm.id = farm_id and farm.owner_id = (select auth.uid())
  ));
