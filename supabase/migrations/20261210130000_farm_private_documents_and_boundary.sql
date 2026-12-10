-- Private farm documents and measured map boundaries.

alter table public.farms
  add column if not exists boundary_geojson jsonb,
  add column if not exists location_latitude double precision,
  add column if not exists location_longitude double precision,
  add column if not exists measured_area_hectares numeric(12, 4),
  add column if not exists area_measurement_method text;

grant update (
  boundary_geojson,
  location_latitude,
  location_longitude,
  measured_area_hectares,
  area_measurement_method
) on public.farms to authenticated;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'farms_location_coordinates_check'
      and conrelid = 'public.farms'::regclass
  ) then
    alter table public.farms
      add constraint farms_location_coordinates_check
      check (
        (location_latitude is null) = (location_longitude is null)
        and (location_latitude is null or location_latitude between -90 and 90)
        and (location_longitude is null or location_longitude between -180 and 180)
      );
  end if;
  if not exists (
    select 1 from pg_constraint
    where conname = 'farms_measured_area_check'
      and conrelid = 'public.farms'::regclass
  ) then
    alter table public.farms
      add constraint farms_measured_area_check
      check (
        measured_area_hectares is null
        or (
          measured_area_hectares > 0
          and boundary_geojson is not null
          and boundary_geojson ->> 'type' = 'Polygon'
          and jsonb_typeof(boundary_geojson -> 'coordinates') = 'array'
        )
      );
  end if;
  if not exists (
    select 1 from pg_constraint
    where conname = 'farms_area_measurement_method_check'
      and conrelid = 'public.farms'::regclass
  ) then
    alter table public.farms
      add constraint farms_area_measurement_method_check
      check (area_measurement_method is null or area_measurement_method in ('gps_assisted', 'map_trace'));
  end if;
end $$;

comment on column public.farms.boundary_geojson is
  'Optional GeoJSON polygon traced on the map or collected from GPS; coordinates use longitude, latitude order.';
comment on column public.farms.measured_area_hectares is
  'Area calculated from boundary_geojson in hectares; separate from the manually entered area_hectares.';

create table if not exists public.farm_documents (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms (id) on delete cascade,
  uploaded_by uuid references public.profiles (id) on delete set null,
  title text not null check (char_length(btrim(title)) between 1 and 120),
  category text not null check (category in ('land_title', 'receipt', 'purchase', 'other')),
  storage_path text not null unique,
  content_type text not null check (
    content_type in ('application/pdf', 'image/jpeg', 'image/png', 'image/webp')
  ),
  file_size integer not null check (file_size between 1 and 15728640),
  created_at timestamptz not null default now(),
  constraint farm_documents_storage_path_check check (
    storage_path like farm_id::text || '/%'
  )
);

create index if not exists farm_documents_farm_created_idx
  on public.farm_documents (farm_id, created_at desc);

alter table public.farm_documents enable row level security;
revoke all on table public.farm_documents from anon, authenticated;
grant select, insert, delete on table public.farm_documents to authenticated;

drop policy if exists "Farm owners can read their farm documents"
  on public.farm_documents;
create policy "Farm owners can read their farm documents"
  on public.farm_documents for select to authenticated
  using (exists (
    select 1 from public.farms farm
    where farm.id = farm_id and farm.owner_id = (select auth.uid())
  ));

drop policy if exists "Farm owners can upload their farm documents"
  on public.farm_documents;
create policy "Farm owners can upload their farm documents"
  on public.farm_documents for insert to authenticated
  with check (
    uploaded_by = (select auth.uid())
    and exists (
      select 1 from public.farms farm
      where farm.id = farm_id and farm.owner_id = (select auth.uid())
    )
  );

drop policy if exists "Farm owners can delete their farm documents"
  on public.farm_documents;
create policy "Farm owners can delete their farm documents"
  on public.farm_documents for delete to authenticated
  using (exists (
    select 1 from public.farms farm
    where farm.id = farm_id and farm.owner_id = (select auth.uid())
  ));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'farm-private-documents',
  'farm-private-documents',
  false,
  15728640,
  array['application/pdf', 'image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update set
  public = false,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Farm owners can read private farm document objects"
  on storage.objects;
create policy "Farm owners can read private farm document objects"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'farm-private-documents'
    and exists (
      select 1 from public.farms farm
      where farm.id::text = split_part(storage.objects.name, '/', 1)
        and farm.owner_id = (select auth.uid())
    )
  );

drop policy if exists "Farm owners can upload private farm document objects"
  on storage.objects;
create policy "Farm owners can upload private farm document objects"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'farm-private-documents'
    and exists (
      select 1 from public.farms farm
      where farm.id::text = split_part(storage.objects.name, '/', 1)
        and farm.owner_id = (select auth.uid())
    )
  );

drop policy if exists "Farm owners can delete private farm document objects"
  on storage.objects;
create policy "Farm owners can delete private farm document objects"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'farm-private-documents'
    and exists (
      select 1 from public.farms farm
      where farm.id::text = split_part(storage.objects.name, '/', 1)
        and farm.owner_id = (select auth.uid())
    )
  );
