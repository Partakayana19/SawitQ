-- SawitQ account profiles and signup role assignment.
-- Auth credentials stay in Supabase Auth; this table stores application profile data.

create type public.sawitq_user_role as enum (
  'petani_mandiri',
  'kelompok',
  'kud',
  'pekerja'
);

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text not null default 'Pengguna'
    check (char_length(full_name) between 1 and 120),
  role public.sawitq_user_role not null default 'petani_mandiri',
  organization_name text not null default ''
    check (char_length(organization_name) <= 160),
  phone text check (phone is null or char_length(phone) <= 32),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.profiles is
  'SawitQ public profile. Authentication credentials are managed only by Supabase Auth.';
comment on column public.profiles.role is
  'Validated app role copied from signup metadata by a database trigger; clients cannot update this column.';

alter table public.profiles enable row level security;

revoke all on table public.profiles from anon, authenticated;
grant select on table public.profiles to authenticated;
grant update (full_name, organization_name, phone) on table public.profiles to authenticated;

create policy "Users can read their own profile"
  on public.profiles
  for select
  to authenticated
  using (id = (select auth.uid()));

create policy "Users can update editable fields on their own profile"
  on public.profiles
  for update
  to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

create or replace function public.set_sawitq_profile_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger set_sawitq_profile_updated_at
  before update on public.profiles
  for each row execute function public.set_sawitq_profile_updated_at();

create or replace function public.handle_new_sawitq_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  requested_role text := coalesce(new.raw_user_meta_data ->> 'role', 'petani_mandiri');
begin
  if requested_role not in ('petani_mandiri', 'kelompok', 'kud', 'pekerja') then
    raise exception 'Unsupported SawitQ signup role: %', requested_role;
  end if;

  insert into public.profiles (id, full_name, role, organization_name)
  values (
    new.id,
    left(coalesce(nullif(btrim(new.raw_user_meta_data ->> 'full_name'), ''), 'Pengguna'), 120),
    requested_role::public.sawitq_user_role,
    left(coalesce(btrim(new.raw_user_meta_data ->> 'organization_name'), ''), 160)
  );

  return new;
end;
$$;

revoke all on function public.handle_new_sawitq_user() from public, anon, authenticated;

create trigger on_auth_user_created_create_sawitq_profile
  after insert on auth.users
  for each row execute function public.handle_new_sawitq_user();

-- Backfill Auth accounts that existed before this migration.
insert into public.profiles (id, full_name, role, organization_name)
select
  users.id,
  left(coalesce(nullif(btrim(users.raw_user_meta_data ->> 'full_name'), ''), 'Pengguna'), 120),
  case lower(coalesce(users.raw_user_meta_data ->> 'role', ''))
    when 'kelompok' then 'kelompok'::public.sawitq_user_role
    when 'kelompok sawit' then 'kelompok'::public.sawitq_user_role
    when 'kud' then 'kud'::public.sawitq_user_role
    when 'kud sawit' then 'kud'::public.sawitq_user_role
    when 'pekerja' then 'pekerja'::public.sawitq_user_role
    when 'pekerja kebun' then 'pekerja'::public.sawitq_user_role
    else 'petani_mandiri'::public.sawitq_user_role
  end,
  left(coalesce(btrim(users.raw_user_meta_data ->> 'organization_name'), ''), 160)
from auth.users as users
on conflict (id) do nothing;
