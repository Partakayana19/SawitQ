-- Persist the human-readable hierarchy selected for the BMKG ADM4 location.
-- Also ensure the ADM4 column exists in case this migration is run by itself.
alter table public.farms
  add column if not exists bmkg_adm4_code text;

alter table public.farms
  add column if not exists bmkg_location_label text;

alter table public.farms
  drop constraint if exists farms_bmkg_adm4_code_format_check;

alter table public.farms
  add constraint farms_bmkg_adm4_code_format_check
  check (
    bmkg_adm4_code is null
    or bmkg_adm4_code ~ '^[0-9]{2}\.[0-9]{2}\.[0-9]{2}\.[0-9]{4}$'
  );

alter table public.farms
  drop constraint if exists farms_bmkg_location_label_check;

alter table public.farms
  add constraint farms_bmkg_location_label_check
  check (
    bmkg_location_label is null or char_length(bmkg_location_label) <= 500
  );

grant update (bmkg_adm4_code, bmkg_location_label)
  on public.farms to authenticated;

comment on column public.farms.bmkg_location_label is
  'Human-readable village, district, regency/city, and province path selected for the BMKG ADM4 location.';

-- Keep the existing RPC versions intact for clients that do not send a label.
create or replace function public.create_farm_with_sisipan_and_soil(
  p_name text,
  p_area_hectares numeric,
  p_address text,
  p_planting_year integer,
  p_normal_count integer,
  p_abnormal_count integer,
  p_sawit_jantan_count integer,
  p_sisipan_batches jsonb,
  p_soil_type text,
  p_bmkg_adm4_code text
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
  if p_bmkg_adm4_code is not null
    and p_bmkg_adm4_code !~ '^[0-9]{2}\.[0-9]{2}\.[0-9]{2}\.[0-9]{4}$' then
    raise exception 'Invalid BMKG ADM4 code';
  end if;

  created_farm_id := public.create_farm_with_sisipan_and_soil(
    p_name,
    p_area_hectares,
    p_address,
    p_planting_year,
    p_normal_count,
    p_abnormal_count,
    p_sawit_jantan_count,
    p_sisipan_batches,
    p_soil_type
  );

  update public.farms
  set bmkg_adm4_code = p_bmkg_adm4_code
  where id = created_farm_id;

  return created_farm_id;
end;
$$;

revoke all on function public.create_farm_with_sisipan_and_soil(
  text, numeric, text, integer, integer, integer, integer, jsonb, text, text
) from public, anon;
grant execute on function public.create_farm_with_sisipan_and_soil(
  text, numeric, text, integer, integer, integer, integer, jsonb, text, text
) to authenticated;

create or replace function public.create_farm_with_sisipan_and_soil(
  p_name text,
  p_area_hectares numeric,
  p_address text,
  p_planting_year integer,
  p_normal_count integer,
  p_abnormal_count integer,
  p_sawit_jantan_count integer,
  p_sisipan_batches jsonb,
  p_soil_type text,
  p_bmkg_adm4_code text,
  p_bmkg_location_label text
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
  if p_bmkg_adm4_code is not null
    and p_bmkg_adm4_code !~ '^[0-9]{2}\.[0-9]{2}\.[0-9]{2}\.[0-9]{4}$' then
    raise exception 'Invalid BMKG ADM4 code';
  end if;
  if (p_bmkg_adm4_code is null) <> (p_bmkg_location_label is null)
    or char_length(coalesce(p_bmkg_location_label, '')) > 500 then
    raise exception 'BMKG location code and label must be provided together';
  end if;

  created_farm_id := public.create_farm_with_sisipan_and_soil(
    p_name,
    p_area_hectares,
    p_address,
    p_planting_year,
    p_normal_count,
    p_abnormal_count,
    p_sawit_jantan_count,
    p_sisipan_batches,
    p_soil_type
  );

  update public.farms
  set bmkg_adm4_code = p_bmkg_adm4_code,
      bmkg_location_label = p_bmkg_location_label
  where id = created_farm_id;

  return created_farm_id;
end;
$$;

revoke all on function public.create_farm_with_sisipan_and_soil(
  text, numeric, text, integer, integer, integer, integer, jsonb, text, text, text
) from public, anon;
grant execute on function public.create_farm_with_sisipan_and_soil(
  text, numeric, text, integer, integer, integer, integer, jsonb, text, text, text
) to authenticated;
