-- Editable farmer profile fields and a separate preferred home-screen farm label.

alter table public.profiles
  add column if not exists preferred_farm_name text not null default ''
  check (char_length(btrim(preferred_farm_name)) <= 120);

grant update (full_name, organization_name, phone, preferred_farm_name)
  on table public.profiles to authenticated;

comment on column public.profiles.preferred_farm_name is
  'Optional label chosen by the farmer for the home dashboard; it does not rename farm records.';
