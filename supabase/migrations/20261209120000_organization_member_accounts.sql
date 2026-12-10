-- Link organization registry members to private Supabase Auth accounts.
-- Passwords are never stored in application tables.

alter type public.sawitq_user_role add value if not exists 'anggota';

alter table public.organization_members
  add column email text,
  add column user_id uuid unique references auth.users (id) on delete set null;

create unique index organization_members_email_lower_unique
  on public.organization_members (lower(email))
  where email is not null;

create index organization_members_user_idx
  on public.organization_members (user_id)
  where user_id is not null;

create or replace function public.sawitq_current_organization_member_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select member.id
  from public.organization_members as member
  where member.user_id = (select auth.uid())
    and public.sawitq_current_role() = 'anggota'
  limit 1
$$;

revoke all on function public.sawitq_current_organization_member_id() from public, anon;
grant execute on function public.sawitq_current_organization_member_id() to authenticated;

create policy "Members can view their own organization membership"
  on public.organization_members
  for select
  to authenticated
  using (
    user_id = (select auth.uid())
    and (select public.sawitq_current_role()) = 'anggota'
  );

-- A member account gets read-only access only to its own payroll and
-- savings/loan statements. Existing group/KUD manager policies remain intact.
create policy "Members can view their own payroll receipts"
  on public.organization_payroll_receipts
  for select
  to authenticated
  using (
    member_id = (select public.sawitq_current_organization_member_id())
    and (select public.sawitq_current_role()) = 'anggota'
  );

create policy "Members can view their applied deductions"
  on public.organization_finance_deductions
  for select
  to authenticated
  using (
    member_id = (select public.sawitq_current_organization_member_id())
    and status = 'applied'
    and (select public.sawitq_current_role()) = 'anggota'
  );

create policy "Members can view their own loans"
  on public.organization_finance_loans
  for select
  to authenticated
  using (
    member_id = (select public.sawitq_current_organization_member_id())
    and (select public.sawitq_current_role()) = 'anggota'
  );

create policy "Members can view their own savings transactions"
  on public.organization_savings_transactions
  for select
  to authenticated
  using (
    member_id = (select public.sawitq_current_organization_member_id())
    and (select public.sawitq_current_role()) = 'anggota'
  );

create policy "Members can view their own loan transactions"
  on public.organization_loan_transactions
  for select
  to authenticated
  using (
    loan_id in (
      select loan.id
      from public.organization_finance_loans as loan
      where loan.member_id = (select public.sawitq_current_organization_member_id())
    )
    and (select public.sawitq_current_role()) = 'anggota'
  );
