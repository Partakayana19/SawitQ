-- Store actual execution results separately from planned care values.

alter table public.farm_care_activities
  add column if not exists completed_at date,
  add column if not exists actual_quantity numeric(12, 2)
    check (actual_quantity is null or actual_quantity > 0),
  add column if not exists actual_cost numeric(14, 2)
    check (actual_cost is null or actual_cost >= 0),
  add column if not exists completion_notes text
    check (completion_notes is null or char_length(completion_notes) <= 1000);

comment on column public.farm_care_activities.actual_quantity is
  'Measured quantity used when completing a planned care activity.';
comment on column public.farm_care_activities.actual_cost is
  'Actual cost entered when completing a planned care activity.';
comment on column public.farm_care_activities.completion_notes is
  'Notes describing the execution result for plan-versus-actual review.';
