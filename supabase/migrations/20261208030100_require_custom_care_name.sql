-- Enforce the manual name for 'lainnya' after the enum value migration commits.

alter table public.farm_care_activities
  add constraint farm_care_custom_activity_name_check
  check (
    activity_type <> 'lainnya'
    or (
      custom_activity_name is not null
      and char_length(btrim(custom_activity_name)) between 1 and 120
    )
  );
