-- Add pruning and user-defined care activity types.
-- Run after 20261208020000_farm_planting_care_harvest.sql.

alter type public.farm_care_activity_type
  add value if not exists 'pruning';

alter type public.farm_care_activity_type
  add value if not exists 'lainnya';

alter table public.farm_care_activities
  add column if not exists custom_activity_name text
  check (
    custom_activity_name is null
    or char_length(btrim(custom_activity_name)) between 1 and 120
  );

comment on column public.farm_care_activities.custom_activity_name is
  'Required display name when activity_type is lainnya; optional for predefined types.';
