-- Allow farm owners to edit farm details and dated sisipan batches.
-- Sisipan totals remain synchronized with batch count changes.

grant update (
  name,
  area_hectares,
  address,
  planting_year,
  normal_count,
  abnormal_count,
  sawit_jantan_count
) on table public.farms to authenticated;

grant update (planted_year, count)
  on table public.farm_sisipan_batches to authenticated;

create policy "Users can update sisipan batches for their farms"
  on public.farm_sisipan_batches
  for update to authenticated
  using (
    exists (
      select 1 from public.farms as farm
      where farm.id = farm_id and farm.owner_id = (select auth.uid())
    )
  )
  with check (
    exists (
      select 1 from public.farms as farm
      where farm.id = farm_id
        and farm.owner_id = (select auth.uid())
        and farm.planting_year is not null
        and planted_year >= farm.planting_year
        and planted_year <= extract(year from current_date)::integer + 1
        and count > 0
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
  elsif tg_op = 'UPDATE' then
    update public.farms
      set sisipan_count = greatest(sisipan_count - old.count, 0) + new.count
      where id = new.farm_id;
    return new;
  end if;
  return null;
end;
$$;

create trigger adjust_farm_sisipan_total_after_update
  after update of count on public.farm_sisipan_batches
  for each row execute function public.adjust_farm_sisipan_total();
