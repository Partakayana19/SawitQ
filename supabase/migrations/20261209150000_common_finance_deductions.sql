-- Create a consistent pending deduction for every eligible member in one
-- transaction: by linked farm count, harvested kilograms, or flat per member.

create or replace function public.finance_add_common_deduction(
  p_title text,
  p_rate numeric,
  p_basis text,
  p_period_start date default null,
  p_period_end date default null
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  inserted_count integer;
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  if char_length(btrim(coalesce(p_title, ''))) not between 1 and 120 then
    raise exception 'Nama potongan wajib diisi (maksimal 120 karakter).';
  end if;
  if p_rate is null or p_rate <= 0 then
    raise exception 'Tarif potongan harus lebih dari nol.';
  end if;
  if p_basis not in ('per_farm', 'per_kg', 'per_member') then
    raise exception 'Dasar perhitungan potongan tidak valid.';
  end if;
  if p_basis = 'per_kg' and (
    p_period_start is null or p_period_end is null or p_period_end < p_period_start
  ) then
    raise exception 'Periode panen untuk potongan per kilogram tidak valid.';
  end if;

  with member_units as (
    select
      member.id as member_id,
      case p_basis
        when 'per_farm' then count(distinct farm.id)::numeric
        when 'per_kg' then coalesce(sum(harvest.weight_kg), 0)::numeric
        else 1::numeric
      end as units
    from public.organization_members as member
    left join public.farms as farm
      on farm.member_id = member.id
      and farm.owner_id = current_user_id
    left join public.farm_harvest_records as harvest
      on p_basis = 'per_kg'
      and harvest.farm_id = farm.id
      and coalesce(harvest.period_end_date, harvest.harvest_date)
          between p_period_start and p_period_end
    where member.organization_id = current_user_id
    group by member.id
  )
  insert into public.organization_finance_deductions (
    organization_id, member_id, title, amount
  )
  select
    current_user_id,
    member_id,
    left(
      btrim(p_title) || case p_basis
        when 'per_farm' then ' (' || units::text || ' kebun)'
        when 'per_kg' then ' (' || units::text || ' kg)'
        else ''
      end,
      120
    ),
    round(p_rate * units, 2)
  from member_units
  where units > 0;

  get diagnostics inserted_count = row_count;
  return inserted_count;
end;
$$;

revoke all on function public.finance_add_common_deduction(text, numeric, text, date, date)
  from public, anon;
grant execute on function public.finance_add_common_deduction(text, numeric, text, date, date)
  to authenticated;
