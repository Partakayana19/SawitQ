-- Fertilizer guide transcription and read-only per-farm calculation support.
-- The values below are transcribed from the supplied image. They are indicative
-- references only and require validation by a qualified agronomist.

alter table public.farms
  add column if not exists soil_type text not null default 'mineral';

grant update (soil_type) on public.farms to authenticated;

create or replace function public.create_farm_with_sisipan_and_soil(
  p_name text,
  p_area_hectares numeric,
  p_address text,
  p_planting_year integer,
  p_normal_count integer,
  p_abnormal_count integer,
  p_sawit_jantan_count integer,
  p_sisipan_batches jsonb,
  p_soil_type text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  created_farm_id uuid;
begin
  if p_soil_type not in ('mineral', 'peat') then
    raise exception 'Unsupported soil type';
  end if;

  created_farm_id := public.create_farm_with_sisipan(
    p_name,
    p_area_hectares,
    p_address,
    p_planting_year,
    p_normal_count,
    p_abnormal_count,
    p_sawit_jantan_count,
    p_sisipan_batches
  );

  update public.farms
  set soil_type = p_soil_type
  where id = created_farm_id;

  return created_farm_id;
end;
$$;

revoke all on function public.create_farm_with_sisipan_and_soil(
  text, numeric, text, integer, integer, integer, integer, jsonb, text
) from public, anon;
grant execute on function public.create_farm_with_sisipan_and_soil(
  text, numeric, text, integer, integer, integer, integer, jsonb, text
) to authenticated;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conrelid = 'public.farms'::regclass
      and conname = 'farms_soil_type_check'
  ) then
    alter table public.farms
      add constraint farms_soil_type_check
      check (soil_type in ('mineral', 'peat'));
  end if;
end
$$;

create table if not exists public.fertilizer_guide_age_bands (
  id uuid primary key default gen_random_uuid(),
  soil_type text not null check (soil_type in ('mineral', 'peat')),
  age_band text not null,
  min_age_years integer not null check (min_age_years >= 0),
  max_age_years integer,
  annual_total_kg numeric(8, 3) not null check (annual_total_kg >= 0),
  constraint fertilizer_guide_age_bands_age_range_check
    check (max_age_years is null or max_age_years >= min_age_years),
  constraint fertilizer_guide_age_bands_soil_band_key unique (soil_type, age_band)
);

create table if not exists public.fertilizer_guide_rates (
  id uuid primary key default gen_random_uuid(),
  age_band_id uuid not null references public.fertilizer_guide_age_bands(id) on delete cascade,
  fertilizer_code text not null,
  fertilizer_name text not null,
  semester_1_kg_per_palm numeric(8, 3) not null check (semester_1_kg_per_palm >= 0),
  semester_2_kg_per_palm numeric(8, 3) not null check (semester_2_kg_per_palm >= 0),
  constraint fertilizer_guide_rates_band_code_key unique (age_band_id, fertilizer_code)
);

alter table public.fertilizer_guide_age_bands enable row level security;
alter table public.fertilizer_guide_rates enable row level security;

drop policy if exists fertilizer_guide_age_bands_authenticated_read
  on public.fertilizer_guide_age_bands;
create policy fertilizer_guide_age_bands_authenticated_read
  on public.fertilizer_guide_age_bands
  for select to authenticated using (true);

drop policy if exists fertilizer_guide_rates_authenticated_read
  on public.fertilizer_guide_rates;
create policy fertilizer_guide_rates_authenticated_read
  on public.fertilizer_guide_rates
  for select to authenticated using (true);

revoke all on public.fertilizer_guide_age_bands from anon, authenticated;
revoke all on public.fertilizer_guide_rates from anon, authenticated;
grant select on public.fertilizer_guide_age_bands to authenticated;
grant select on public.fertilizer_guide_rates to authenticated;

insert into public.fertilizer_guide_age_bands
  (soil_type, age_band, min_age_years, max_age_years, annual_total_kg)
values
  ('mineral', '3-4', 3, 4, 8.85),
  ('mineral', '5-8', 5, 8, 9.88),
  ('mineral', '9-15', 9, 15, 11.10),
  ('mineral', '16-20', 16, 20, 9.85),
  ('mineral', '>20', 21, null, 8.83),
  ('peat', '3-4', 3, 4, 9.76),
  ('peat', '5-8', 5, 8, 11.07),
  ('peat', '9-15', 9, 15, 12.38),
  ('peat', '16-20', 16, 20, 11.09),
  ('peat', '>20', 21, null, 10.05)
on conflict (soil_type, age_band) do update set
  min_age_years = excluded.min_age_years,
  max_age_years = excluded.max_age_years,
  annual_total_kg = excluded.annual_total_kg;

with rate_seed (soil_type, age_band, fertilizer_code, fertilizer_name,
                semester_1_kg_per_palm, semester_2_kg_per_palm) as (
  values
    ('mineral', '3-4', 'UREA', 'Urea', 1.250::numeric, 1.250::numeric),
    ('mineral', '3-4', 'TSP', 'TSP', 1.000, 0.500),
    ('mineral', '3-4', 'MOP', 'MOP', 1.250, 1.250),
    ('mineral', '3-4', 'DOLOMIT', 'Dolomit', 1.250, 1.000),
    ('mineral', '3-4', 'BORAX', 'Borax', 0.100, 0.100),
    ('mineral', '5-8', 'UREA', 'Urea', 1.250, 1.500),
    ('mineral', '5-8', 'TSP', 'TSP', 1.250, 0.500),
    ('mineral', '5-8', 'MOP', 'MOP', 1.500, 1.250),
    ('mineral', '5-8', 'DOLOMIT', 'Dolomit', 1.250, 1.250),
    ('mineral', '5-8', 'BORAX', 'Borax', 0.125, 0.125),
    ('mineral', '9-15', 'UREA', 'Urea', 1.750, 1.500),
    ('mineral', '9-15', 'TSP', 'TSP', 1.250, 0.750),
    ('mineral', '9-15', 'MOP', 'MOP', 1.500, 1.500),
    ('mineral', '9-15', 'DOLOMIT', 'Dolomit', 1.500, 1.250),
    ('mineral', '9-15', 'BORAX', 'Borax', 0.100, 0.100),
    ('mineral', '16-20', 'UREA', 'Urea', 1.250, 1.500),
    ('mineral', '16-20', 'TSP', 'TSP', 1.250, 0.500),
    ('mineral', '16-20', 'MOP', 'MOP', 1.500, 1.250),
    ('mineral', '16-20', 'DOLOMIT', 'Dolomit', 1.250, 1.250),
    ('mineral', '16-20', 'BORAX', 'Borax', 0.100, 0.100),
    ('mineral', '>20', 'UREA', 'Urea', 1.250, 1.250),
    ('mineral', '>20', 'TSP', 'TSP', 1.000, 0.750),
    ('mineral', '>20', 'MOP', 'MOP', 1.250, 1.000),
    ('mineral', '>20', 'DOLOMIT', 'Dolomit', 1.250, 1.000),
    ('mineral', '>20', 'BORAX', 'Borax', 0.075, 0.075),

    ('peat', '3-4', 'UREA', 'Urea', 1.250, 1.250),
    ('peat', '3-4', 'RP', 'RP', 1.250, 0.750),
    ('peat', '3-4', 'MOP', 'MOP', 1.500, 1.250),
    ('peat', '3-4', 'DOLOMIT', 'Dolomit', 1.500, 0.750),
    ('peat', '3-4', 'BORAX', 'Borax', 0.050, 0.050),
    ('peat', '3-4', 'CASO4', 'CaSO4', 0.050, 0.015),
    ('peat', '3-4', 'ZNSO4', 'ZnSO4', 0.060, 0.015),
    ('peat', '5-8', 'UREA', 'Urea', 1.500, 1.250),
    ('peat', '5-8', 'RP', 'RP', 1.500, 0.750),
    ('peat', '5-8', 'MOP', 'MOP', 1.750, 1.500),
    ('peat', '5-8', 'DOLOMIT', 'Dolomit', 1.500, 1.000),
    ('peat', '5-8', 'BORAX', 'Borax', 0.075, 0.050),
    ('peat', '5-8', 'CASO4', 'CaSO4', 0.060, 0.050),
    ('peat', '5-8', 'ZNSO4', 'ZnSO4', 0.050, 0.050),
    ('peat', '9-15', 'UREA', 'Urea', 1.500, 1.500),
    ('peat', '9-15', 'RP', 'RP', 1.750, 1.000),
    ('peat', '9-15', 'MOP', 'MOP', 2.000, 1.500),
    ('peat', '9-15', 'DOLOMIT', 'Dolomit', 1.500, 1.250),
    ('peat', '9-15', 'BORAX', 'Borax', 0.100, 0.050),
    ('peat', '9-15', 'CASO4', 'CaSO4', 0.075, 0.050),
    ('peat', '9-15', 'ZNSO4', 'ZnSO4', 0.050, 0.050),
    ('peat', '16-20', 'UREA', 'Urea', 1.500, 1.250),
    ('peat', '16-20', 'RP', 'RP', 1.500, 0.750),
    ('peat', '16-20', 'MOP', 'MOP', 1.750, 1.500),
    ('peat', '16-20', 'DOLOMIT', 'Dolomit', 1.500, 1.000),
    ('peat', '16-20', 'BORAX', 'Borax', 0.075, 0.050),
    ('peat', '16-20', 'CASO4', 'CaSO4', 0.060, 0.050),
    ('peat', '16-20', 'ZNSO4', 'ZnSO4', 0.050, 0.050),
    ('peat', '>20', 'UREA', 'Urea', 1.250, 1.250),
    ('peat', '>20', 'RP', 'RP', 1.500, 0.750),
    ('peat', '>20', 'MOP', 'MOP', 1.500, 1.250),
    ('peat', '>20', 'DOLOMIT', 'Dolomit', 1.500, 0.750),
    ('peat', '>20', 'BORAX', 'Borax', 0.050, 0.050),
    ('peat', '>20', 'CASO4', 'CaSO4', 0.050, 0.050),
    ('peat', '>20', 'ZNSO4', 'ZnSO4', 0.050, 0.050)
)
insert into public.fertilizer_guide_rates
  (age_band_id, fertilizer_code, fertilizer_name,
   semester_1_kg_per_palm, semester_2_kg_per_palm)
select bands.id, seed.fertilizer_code, seed.fertilizer_name,
       seed.semester_1_kg_per_palm, seed.semester_2_kg_per_palm
from rate_seed seed
join public.fertilizer_guide_age_bands bands
  on bands.soil_type = seed.soil_type and bands.age_band = seed.age_band
on conflict (age_band_id, fertilizer_code) do update set
  fertilizer_name = excluded.fertilizer_name,
  semester_1_kg_per_palm = excluded.semester_1_kg_per_palm,
  semester_2_kg_per_palm = excluded.semester_2_kg_per_palm;
