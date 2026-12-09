-- Allow one harvest record to represent an inclusive multi-day harvest period.
alter table public.farm_harvest_records
  add column if not exists period_start_date date,
  add column if not exists period_end_date date;

update public.farm_harvest_records
set period_start_date = coalesce(period_start_date, harvest_date),
    period_end_date = coalesce(period_end_date, harvest_date)
where period_start_date is null or period_end_date is null;

alter table public.farm_harvest_records
  alter column period_start_date set not null,
  alter column period_end_date set not null;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conrelid = 'public.farm_harvest_records'::regclass
      and conname = 'farm_harvest_records_period_order_check'
  ) then
    alter table public.farm_harvest_records
      add constraint farm_harvest_records_period_order_check
      check (period_end_date >= period_start_date);
  end if;
end
$$;

create index if not exists farm_harvest_records_farm_period_idx
  on public.farm_harvest_records (farm_id, period_end_date desc);

comment on column public.farm_harvest_records.period_start_date is
  'Inclusive first day of the harvest period summarized by this record.';
comment on column public.farm_harvest_records.period_end_date is
  'Inclusive last day of the harvest period; the recorded total weight is attributed to this date for period summaries.';
