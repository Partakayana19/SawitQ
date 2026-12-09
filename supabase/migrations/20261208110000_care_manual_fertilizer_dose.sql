-- Store manually entered fertilizer dose per palm separately from the total
-- quantity planned for the whole farm.
alter table public.farm_care_activities
  add column if not exists dose_per_palm numeric(12, 4);

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conrelid = 'public.farm_care_activities'::regclass
      and conname = 'farm_care_activities_dose_per_palm_check'
  ) then
    alter table public.farm_care_activities
      add constraint farm_care_activities_dose_per_palm_check
      check (dose_per_palm is null or dose_per_palm > 0);
  end if;
end
$$;

comment on column public.farm_care_activities.dose_per_palm is
  'Optional manual fertilizer dose per palm in the activity unit; quantity stores the calculated farm total.';
