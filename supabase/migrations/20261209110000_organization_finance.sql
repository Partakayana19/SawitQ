-- Finance, savings, deductions, loans, and integrated payroll receipts for
-- Kelompok/KUD organizations. All writes are made atomically through RPCs.

create table public.organization_payroll_receipts (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.profiles (id) on delete cascade,
  member_id uuid not null references public.organization_members (id) on delete restrict,
  period_start date not null,
  period_end date not null,
  gross_salary numeric(14, 2) not null check (gross_salary >= 0),
  deduction_total numeric(14, 2) not null default 0 check (deduction_total >= 0),
  savings_contribution numeric(14, 2) not null default 0 check (savings_contribution >= 0),
  loan_repayment numeric(14, 2) not null default 0 check (loan_repayment >= 0),
  net_salary numeric(14, 2) not null check (net_salary >= 0),
  created_at timestamptz not null default now(),
  constraint organization_payroll_period_valid check (period_end >= period_start),
  constraint organization_payroll_net_valid check (
    net_salary = gross_salary - deduction_total - savings_contribution - loan_repayment
  ),
  constraint organization_payroll_member_period_unique
    unique (organization_id, member_id, period_start, period_end)
);

create index organization_payroll_org_created_idx
  on public.organization_payroll_receipts (organization_id, created_at desc);

create table public.organization_finance_deductions (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.profiles (id) on delete cascade,
  member_id uuid not null references public.organization_members (id) on delete restrict,
  payroll_receipt_id uuid references public.organization_payroll_receipts (id) on delete set null,
  title text not null check (char_length(btrim(title)) between 1 and 120),
  amount numeric(14, 2) not null check (amount > 0),
  status text not null default 'pending'
    check (status in ('pending', 'applied', 'cancelled')),
  created_at timestamptz not null default now()
);

create index organization_deductions_org_status_idx
  on public.organization_finance_deductions (organization_id, status, created_at desc);
create index organization_deductions_member_idx
  on public.organization_finance_deductions (organization_id, member_id, status);

create table public.organization_finance_loans (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.profiles (id) on delete cascade,
  member_id uuid not null references public.organization_members (id) on delete restrict,
  principal_amount numeric(14, 2) not null check (principal_amount > 0),
  outstanding_amount numeric(14, 2) not null check (outstanding_amount >= 0),
  purpose text not null default '' check (char_length(purpose) <= 240),
  status text not null default 'active' check (status in ('active', 'paid')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint organization_loan_balance_valid check (outstanding_amount <= principal_amount)
);

create index organization_loans_org_status_idx
  on public.organization_finance_loans (organization_id, status, created_at desc);

create table public.organization_savings_transactions (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.profiles (id) on delete cascade,
  member_id uuid not null references public.organization_members (id) on delete restrict,
  payroll_receipt_id uuid references public.organization_payroll_receipts (id) on delete set null,
  transaction_type text not null check (transaction_type in ('deposit', 'withdrawal')),
  source text not null check (source in ('manual', 'payroll')),
  amount numeric(14, 2) not null check (amount > 0),
  description text not null default '' check (char_length(description) <= 240),
  created_at timestamptz not null default now()
);

create index organization_savings_org_created_idx
  on public.organization_savings_transactions (organization_id, created_at desc);
create index organization_savings_member_idx
  on public.organization_savings_transactions (organization_id, member_id, created_at desc);

create table public.organization_loan_transactions (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.profiles (id) on delete cascade,
  loan_id uuid not null references public.organization_finance_loans (id) on delete cascade,
  payroll_receipt_id uuid references public.organization_payroll_receipts (id) on delete set null,
  transaction_type text not null check (transaction_type in ('disbursement', 'repayment')),
  amount numeric(14, 2) not null check (amount > 0),
  description text not null default '' check (char_length(description) <= 240),
  created_at timestamptz not null default now()
);

create index organization_loan_transactions_org_created_idx
  on public.organization_loan_transactions (organization_id, created_at desc);
create index organization_loan_transactions_loan_idx
  on public.organization_loan_transactions (loan_id, created_at desc);

-- Organization members are managed by the same Kelompok/KUD account that owns
-- the corresponding finance records. Reads are scoped to that account.

alter table public.organization_payroll_receipts enable row level security;
alter table public.organization_finance_deductions enable row level security;
alter table public.organization_finance_loans enable row level security;
alter table public.organization_savings_transactions enable row level security;
alter table public.organization_loan_transactions enable row level security;

revoke all on table public.organization_payroll_receipts from anon, authenticated;
revoke all on table public.organization_finance_deductions from anon, authenticated;
revoke all on table public.organization_finance_loans from anon, authenticated;
revoke all on table public.organization_savings_transactions from anon, authenticated;
revoke all on table public.organization_loan_transactions from anon, authenticated;

grant select on table public.organization_payroll_receipts to authenticated;
grant select on table public.organization_finance_deductions to authenticated;
grant select on table public.organization_finance_loans to authenticated;
grant select on table public.organization_savings_transactions to authenticated;
grant select on table public.organization_loan_transactions to authenticated;

create policy "Organizations can view their payroll receipts"
  on public.organization_payroll_receipts for select to authenticated
  using (
    organization_id = (select auth.uid())
    and (select public.sawitq_current_role()) in ('kelompok', 'kud')
  );
create policy "Organizations can view their deductions"
  on public.organization_finance_deductions for select to authenticated
  using (
    organization_id = (select auth.uid())
    and (select public.sawitq_current_role()) in ('kelompok', 'kud')
  );
create policy "Organizations can view their loans"
  on public.organization_finance_loans for select to authenticated
  using (
    organization_id = (select auth.uid())
    and (select public.sawitq_current_role()) in ('kelompok', 'kud')
  );
create policy "Organizations can view their savings transactions"
  on public.organization_savings_transactions for select to authenticated
  using (
    organization_id = (select auth.uid())
    and (select public.sawitq_current_role()) in ('kelompok', 'kud')
  );
create policy "Organizations can view their loan transactions"
  on public.organization_loan_transactions for select to authenticated
  using (
    organization_id = (select auth.uid())
    and (select public.sawitq_current_role()) in ('kelompok', 'kud')
  );

create or replace function public.finance_add_deduction(
  p_member_id uuid,
  p_title text,
  p_amount numeric
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  new_id uuid;
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  if p_amount is null or p_amount <= 0 then
    raise exception 'Nominal potongan harus lebih dari nol.';
  end if;
  if not exists (
    select 1 from public.organization_members as member
    where member.id = p_member_id and member.organization_id = current_user_id
  ) then
    raise exception 'Anggota tidak ditemukan pada organisasi ini.';
  end if;

  insert into public.organization_finance_deductions (
    organization_id, member_id, title, amount
  ) values (
    current_user_id, p_member_id, btrim(p_title), p_amount
  ) returning id into new_id;
  return new_id;
end;
$$;

create or replace function public.finance_create_loan(
  p_member_id uuid,
  p_principal_amount numeric,
  p_purpose text default ''
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  new_loan_id uuid;
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  if p_principal_amount is null or p_principal_amount <= 0 then
    raise exception 'Nominal pinjaman harus lebih dari nol.';
  end if;
  if not exists (
    select 1 from public.organization_members as member
    where member.id = p_member_id and member.organization_id = current_user_id
  ) then
    raise exception 'Anggota tidak ditemukan pada organisasi ini.';
  end if;

  insert into public.organization_finance_loans (
    organization_id, member_id, principal_amount, outstanding_amount, purpose
  ) values (
    current_user_id, p_member_id, p_principal_amount, p_principal_amount,
    left(coalesce(btrim(p_purpose), ''), 240)
  ) returning id into new_loan_id;

  insert into public.organization_loan_transactions (
    organization_id, loan_id, transaction_type, amount, description
  ) values (
    current_user_id, new_loan_id, 'disbursement', p_principal_amount,
    'Pencairan pinjaman'
  );
  return new_loan_id;
end;
$$;

create or replace function public.finance_record_savings(
  p_member_id uuid,
  p_transaction_type text,
  p_amount numeric,
  p_description text default ''
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  current_balance numeric(14, 2);
  new_id uuid;
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  if p_transaction_type not in ('deposit', 'withdrawal') then
    raise exception 'Jenis transaksi simpanan tidak valid.';
  end if;
  if p_amount is null or p_amount <= 0 then
    raise exception 'Nominal simpanan harus lebih dari nol.';
  end if;
  if not exists (
    select 1 from public.organization_members as member
    where member.id = p_member_id and member.organization_id = current_user_id
  ) then
    raise exception 'Anggota tidak ditemukan pada organisasi ini.';
  end if;

  perform pg_advisory_xact_lock(hashtext(p_member_id::text));
  select coalesce(sum(case
    when savings.transaction_type = 'deposit' then savings.amount
    else -savings.amount
  end), 0)
  into current_balance
  from public.organization_savings_transactions as savings
  where savings.organization_id = current_user_id
    and savings.member_id = p_member_id;

  if p_transaction_type = 'withdrawal' and p_amount > current_balance then
    raise exception 'Saldo simpanan anggota tidak mencukupi.';
  end if;

  insert into public.organization_savings_transactions (
    organization_id, member_id, transaction_type, source, amount, description
  ) values (
    current_user_id, p_member_id, p_transaction_type, 'manual', p_amount,
    left(coalesce(btrim(p_description), ''), 240)
  ) returning id into new_id;
  return new_id;
end;
$$;

create or replace function public.finance_record_loan_repayment(
  p_loan_id uuid,
  p_amount numeric,
  p_description text default 'Pembayaran pinjaman'
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  current_loan public.organization_finance_loans%rowtype;
  new_id uuid;
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  if p_amount is null or p_amount <= 0 then
    raise exception 'Nominal pembayaran harus lebih dari nol.';
  end if;

  select * into current_loan
  from public.organization_finance_loans as loan
  where loan.id = p_loan_id and loan.organization_id = current_user_id
  for update;
  if not found or current_loan.status <> 'active' then
    raise exception 'Pinjaman aktif tidak ditemukan.';
  end if;
  if p_amount > current_loan.outstanding_amount then
    raise exception 'Pembayaran melebihi sisa pinjaman.';
  end if;

  update public.organization_finance_loans
  set outstanding_amount = outstanding_amount - p_amount,
      status = case when outstanding_amount - p_amount = 0 then 'paid' else 'active' end,
      updated_at = now()
  where id = p_loan_id;

  insert into public.organization_loan_transactions (
    organization_id, loan_id, transaction_type, amount, description
  ) values (
    current_user_id, p_loan_id, 'repayment', p_amount,
    left(coalesce(btrim(p_description), ''), 240)
  ) returning id into new_id;
  return new_id;
end;
$$;

create or replace function public.finance_create_payroll_receipt(
  p_member_id uuid,
  p_period_start date,
  p_period_end date,
  p_gross_salary numeric,
  p_deduction_ids uuid[] default '{}'::uuid[],
  p_savings_contribution numeric default 0,
  p_loan_id uuid default null,
  p_loan_repayment numeric default 0
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  manual_deductions numeric(14, 2) := 0;
  pending_count integer := 0;
  loan_balance numeric(14, 2) := 0;
  total_withheld numeric(14, 2) := 0;
  net_amount numeric(14, 2) := 0;
  receipt_id uuid;
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  if p_period_start is null or p_period_end is null or p_period_end < p_period_start then
    raise exception 'Periode gajian tidak valid.';
  end if;
  if p_gross_salary is null or p_gross_salary < 0
    or coalesce(p_savings_contribution, 0) < 0
    or coalesce(p_loan_repayment, 0) < 0 then
    raise exception 'Nominal gajian dan potongan tidak valid.';
  end if;
  if not exists (
    select 1 from public.organization_members as member
    where member.id = p_member_id and member.organization_id = current_user_id
  ) then
    raise exception 'Anggota tidak ditemukan pada organisasi ini.';
  end if;

  perform 1
  from public.organization_finance_deductions as deduction
  where deduction.id = any(coalesce(p_deduction_ids, '{}'::uuid[]))
    and deduction.organization_id = current_user_id
    and deduction.member_id = p_member_id
    and deduction.status = 'pending'
  for update;

  select count(*), coalesce(sum(deduction.amount), 0)
  into pending_count, manual_deductions
  from public.organization_finance_deductions as deduction
  where deduction.id = any(coalesce(p_deduction_ids, '{}'::uuid[]))
    and deduction.organization_id = current_user_id
    and deduction.member_id = p_member_id
    and deduction.status = 'pending';
  if pending_count <> cardinality(coalesce(p_deduction_ids, '{}'::uuid[])) then
    raise exception 'Ada potongan yang bukan milik anggota atau sudah digunakan.';
  end if;

  if coalesce(p_loan_repayment, 0) > 0 then
    if p_loan_id is null then
      raise exception 'Pilih pinjaman untuk pembayaran gajian.';
    end if;
    select loan.outstanding_amount into loan_balance
    from public.organization_finance_loans as loan
    where loan.id = p_loan_id
      and loan.organization_id = current_user_id
      and loan.member_id = p_member_id
      and loan.status = 'active'
    for update;
    if not found or p_loan_repayment > loan_balance then
      raise exception 'Pinjaman anggota tidak aktif atau nominal melebihi saldo.';
    end if;
  elsif p_loan_id is not null then
    raise exception 'Nominal pembayaran pinjaman harus lebih dari nol.';
  end if;

  total_withheld := manual_deductions
    + coalesce(p_savings_contribution, 0)
    + coalesce(p_loan_repayment, 0);
  net_amount := p_gross_salary - total_withheld;
  if net_amount < 0 then
    raise exception 'Total potongan dan simpan pinjam melebihi gaji kotor.';
  end if;

  insert into public.organization_payroll_receipts (
    organization_id, member_id, period_start, period_end, gross_salary,
    deduction_total, savings_contribution, loan_repayment, net_salary
  ) values (
    current_user_id, p_member_id, p_period_start, p_period_end, p_gross_salary,
    manual_deductions, coalesce(p_savings_contribution, 0),
    coalesce(p_loan_repayment, 0), net_amount
  ) returning id into receipt_id;

  if cardinality(coalesce(p_deduction_ids, '{}'::uuid[])) > 0 then
    update public.organization_finance_deductions
    set status = 'applied', payroll_receipt_id = receipt_id
    where id = any(p_deduction_ids)
      and organization_id = current_user_id
      and member_id = p_member_id;
  end if;

  if coalesce(p_savings_contribution, 0) > 0 then
    insert into public.organization_savings_transactions (
      organization_id, member_id, payroll_receipt_id, transaction_type,
      source, amount, description
    ) values (
      current_user_id, p_member_id, receipt_id, 'deposit', 'payroll',
      p_savings_contribution, 'Simpanan dipotong dari gajian'
    );
  end if;

  if coalesce(p_loan_repayment, 0) > 0 then
    update public.organization_finance_loans
    set outstanding_amount = outstanding_amount - p_loan_repayment,
        status = case
          when outstanding_amount - p_loan_repayment = 0 then 'paid'
          else 'active'
        end,
        updated_at = now()
    where id = p_loan_id;

    insert into public.organization_loan_transactions (
      organization_id, loan_id, payroll_receipt_id, transaction_type,
      amount, description
    ) values (
      current_user_id, p_loan_id, receipt_id, 'repayment',
      p_loan_repayment, 'Angsuran dipotong dari gajian'
    );
  end if;

  return receipt_id;
end;
$$;

revoke all on function public.finance_add_deduction(uuid, text, numeric) from public, anon;
revoke all on function public.finance_create_loan(uuid, numeric, text) from public, anon;
revoke all on function public.finance_record_savings(uuid, text, numeric, text) from public, anon;
revoke all on function public.finance_record_loan_repayment(uuid, numeric, text) from public, anon;
revoke all on function public.finance_create_payroll_receipt(uuid, date, date, numeric, uuid[], numeric, uuid, numeric) from public, anon;
grant execute on function public.finance_add_deduction(uuid, text, numeric) to authenticated;
grant execute on function public.finance_create_loan(uuid, numeric, text) to authenticated;
grant execute on function public.finance_record_savings(uuid, text, numeric, text) to authenticated;
grant execute on function public.finance_record_loan_repayment(uuid, numeric, text) to authenticated;
grant execute on function public.finance_create_payroll_receipt(uuid, date, date, numeric, uuid[], numeric, uuid, numeric) to authenticated;
