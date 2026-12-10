-- Link organization-managed farms to an existing organization member.
-- The organization remains the farm owner; member_id is only an association.

alter table public.farms
  add column member_id uuid references public.organization_members (id) on delete set null;

create index farms_member_idx
  on public.farms (member_id)
  where member_id is not null;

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
  p_bmkg_location_label text,
  p_member_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  created_farm_id uuid;
begin
  if current_user_id is null then
    raise exception 'Authentication required';
  end if;

  if p_member_id is not null and not exists (
    select 1
    from public.organization_members as member
    where member.id = p_member_id
      and member.organization_id = current_user_id
  ) then
    raise exception 'Anggota tidak ditemukan pada organisasi ini.';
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
    p_soil_type,
    p_bmkg_adm4_code,
    p_bmkg_location_label
  );

  update public.farms
  set member_id = p_member_id
  where id = created_farm_id
    and owner_id = current_user_id;

  return created_farm_id;
end;
$$;

revoke all on function public.create_farm_with_sisipan_and_soil(
  text, numeric, text, integer, integer, integer, integer, jsonb,
  text, text, text, uuid
) from public, anon;
grant execute on function public.create_farm_with_sisipan_and_soil(
  text, numeric, text, integer, integer, integer, integer, jsonb,
  text, text, text, uuid
) to authenticated;
