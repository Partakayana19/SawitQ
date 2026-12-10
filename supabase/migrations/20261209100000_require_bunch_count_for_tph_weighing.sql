-- Require bunch counts for new or edited TPH weighing records while keeping
-- existing historical records readable until users fill in missing counts.
do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conrelid = 'public.farm_harvest_records'::regclass
      and conname = 'harvest_timbang_tph_bunch_count_check'
  ) then
    alter table public.farm_harvest_records
      add constraint harvest_timbang_tph_bunch_count_check
      check (method <> 'timbang_tph' or bunch_count is not null)
      not valid;
  end if;
end
$$;
