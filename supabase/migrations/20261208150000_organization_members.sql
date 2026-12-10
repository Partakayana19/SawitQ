-- Member registry for Kelompok and KUD organizations.

create table public.organization_members (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.profiles (id) on delete cascade,
  member_name text not null
    check (char_length(btrim(member_name)) between 1 and 120),
  farm_number text not null
    check (char_length(btrim(farm_number)) between 1 and 64),
  created_at timestamptz not null default now()
);

create index organization_members_org_created_idx
  on public.organization_members (organization_id, created_at desc);

alter table public.organization_members enable row level security;

revoke all on table public.organization_members from anon, authenticated;
grant select, insert on table public.organization_members to authenticated;

create policy "Kelompok and KUD can view their members"
  on public.organization_members
  for select
  to authenticated
  using (
    organization_id = (select auth.uid())
    and (select public.sawitq_current_role()) in ('kelompok', 'kud')
  );

create policy "Kelompok and KUD can add their members"
  on public.organization_members
  for insert
  to authenticated
  with check (
    organization_id = (select auth.uid())
    and (select public.sawitq_current_role()) in ('kelompok', 'kud')
  );