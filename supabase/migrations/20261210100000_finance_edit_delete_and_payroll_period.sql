-- Safe, auditable-by-ledger finance editing/deletion and payroll period guard.
-- Payroll entries remain unique per organization/member/date-range; this
-- migration adds transactional updates that reverse linked balances first.

create or replace function public.finance_update_payroll_receipt(
  p_receipt_id uuid,
  p_period_start date,
  p_period_end date,
  p_gross_salary numeric,
  p_deduction_ids uuid[] default '{}'::uuid[],
  p_savings_contribution numeric default 0,
  p_loan_id uuid default null,
  p_loan_repayment numeric default 0
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  receipt_row public.organization_payroll_receipts%rowtype;
  previous_loan_id uuid;
  previous_loan_amount numeric(14, 2) := 0;
  deductions_total numeric(14, 2) := 0;
  selected_count integer := 0;
  loan_balance numeric(14, 2) := 0;
  net_amount numeric(14, 2);
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  select * into receipt_row
  from public.organization_payroll_receipts
  where id = p_receipt_id and organization_id = current_user_id
  for update;
  if not found then raise exception 'Nota gajian tidak ditemukan.'; end if;
  if p_period_start is null or p_period_end is null or p_period_end < p_period_start then
    raise exception 'Periode timbang tidak valid.';
  end if;
  if p_gross_salary is null or p_gross_salary < 0
    or coalesce(p_savings_contribution, 0) < 0
    or coalesce(p_loan_repayment, 0) < 0 then
    raise exception 'Nominal gajian dan potongan tidak valid.';
  end if;

  -- Undo all prior linked ledger effects within this transaction.
  update public.organization_finance_deductions
  set status = 'pending', payroll_receipt_id = null
  where payroll_receipt_id = p_receipt_id and organization_id = current_user_id;
  delete from public.organization_savings_transactions
  where payroll_receipt_id = p_receipt_id and organization_id = current_user_id;
  select loan_id, amount into previous_loan_id, previous_loan_amount
  from public.organization_loan_transactions
  where payroll_receipt_id = p_receipt_id
    and organization_id = current_user_id
    and transaction_type = 'repayment'
  for update;
  if previous_loan_id is not null then
    update public.organization_finance_loans
    set outstanding_amount = outstanding_amount + previous_loan_amount,
        status = 'active', updated_at = now()
    where id = previous_loan_id and organization_id = current_user_id;
    delete from public.organization_loan_transactions
    where payroll_receipt_id = p_receipt_id and organization_id = current_user_id;
  end if;

  perform 1
  from public.organization_finance_deductions
  where id = any(coalesce(p_deduction_ids, '{}'::uuid[]))
    and organization_id = current_user_id
    and member_id = receipt_row.member_id
    and status = 'pending'
  for update;
  select count(*), coalesce(sum(amount), 0)
  into selected_count, deductions_total
  from public.organization_finance_deductions
  where id = any(coalesce(p_deduction_ids, '{}'::uuid[]))
    and organization_id = current_user_id
    and member_id = receipt_row.member_id
    and status = 'pending';
  if selected_count <> cardinality(coalesce(p_deduction_ids, '{}'::uuid[])) then
    raise exception 'Ada potongan yang bukan milik anggota atau sudah digunakan.';
  end if;

  if coalesce(p_loan_repayment, 0) > 0 then
    if p_loan_id is null then raise exception 'Pilih pinjaman untuk angsuran.'; end if;
    select outstanding_amount into loan_balance
    from public.organization_finance_loans
    where id = p_loan_id and organization_id = current_user_id
      and member_id = receipt_row.member_id and status = 'active'
    for update;
    if not found or p_loan_repayment > loan_balance then
      raise exception 'Pinjaman tidak aktif atau nominal melebihi saldo.';
    end if;
  elsif p_loan_id is not null then
    raise exception 'Nominal angsuran harus lebih dari nol.';
  end if;

  net_amount := p_gross_salary - deductions_total
    - coalesce(p_savings_contribution, 0) - coalesce(p_loan_repayment, 0);
  if net_amount < 0 then raise exception 'Total potongan melebihi gaji kotor.'; end if;

  update public.organization_payroll_receipts
  set period_start = p_period_start, period_end = p_period_end,
      gross_salary = p_gross_salary, deduction_total = deductions_total,
      savings_contribution = coalesce(p_savings_contribution, 0),
      loan_repayment = coalesce(p_loan_repayment, 0), net_salary = net_amount
  where id = p_receipt_id;

  update public.organization_finance_deductions
  set status = 'applied', payroll_receipt_id = p_receipt_id
  where id = any(coalesce(p_deduction_ids, '{}'::uuid[]))
    and organization_id = current_user_id;
  if coalesce(p_savings_contribution, 0) > 0 then
    insert into public.organization_savings_transactions (
      organization_id, member_id, payroll_receipt_id, transaction_type,
      source, amount, description
    ) values (
      current_user_id, receipt_row.member_id, p_receipt_id, 'deposit', 'payroll',
      p_savings_contribution, 'Simpanan dipotong dari gajian'
    );
  end if;
  if coalesce(p_loan_repayment, 0) > 0 then
    update public.organization_finance_loans
    set outstanding_amount = outstanding_amount - p_loan_repayment,
        status = case when outstanding_amount - p_loan_repayment = 0 then 'paid' else 'active' end,
        updated_at = now()
    where id = p_loan_id;
    insert into public.organization_loan_transactions (
      organization_id, loan_id, payroll_receipt_id, transaction_type,
      amount, description
    ) values (
      current_user_id, p_loan_id, p_receipt_id, 'repayment',
      p_loan_repayment, 'Angsuran dipotong dari gajian'
    );
  end if;
end;
$$;

create or replace function public.finance_delete_payroll_receipt(p_receipt_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  receipt_row public.organization_payroll_receipts%rowtype;
  linked_loan_id uuid;
  linked_amount numeric(14, 2);
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  select * into receipt_row
  from public.organization_payroll_receipts
  where id = p_receipt_id and organization_id = current_user_id
  for update;
  if not found then raise exception 'Nota gajian tidak ditemukan.'; end if;
  update public.organization_finance_deductions
  set status = 'pending', payroll_receipt_id = null
  where payroll_receipt_id = p_receipt_id and organization_id = current_user_id;
  delete from public.organization_savings_transactions
  where payroll_receipt_id = p_receipt_id and organization_id = current_user_id;
  select loan_id, amount into linked_loan_id, linked_amount
  from public.organization_loan_transactions
  where payroll_receipt_id = p_receipt_id and organization_id = current_user_id
    and transaction_type = 'repayment'
  for update;
  if linked_loan_id is not null then
    update public.organization_finance_loans
    set outstanding_amount = outstanding_amount + linked_amount,
        status = 'active', updated_at = now()
    where id = linked_loan_id and organization_id = current_user_id;
    delete from public.organization_loan_transactions
    where payroll_receipt_id = p_receipt_id and organization_id = current_user_id;
  end if;
  delete from public.organization_payroll_receipts
  where id = p_receipt_id and organization_id = current_user_id;
end;
$$;

create or replace function public.finance_update_deduction(
  p_deduction_id uuid, p_title text, p_amount numeric
)
returns void language plpgsql security definer set search_path = '' as $$
declare
  current_user_id uuid := auth.uid();
  deduction_row public.organization_finance_deductions%rowtype;
  receipt_row public.organization_payroll_receipts%rowtype;
  linked_receipt_id uuid;
  delta_amount numeric(14, 2);
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  if char_length(btrim(coalesce(p_title, ''))) not between 1 and 120
    or p_amount is null or p_amount <= 0 then raise exception 'Nama dan nominal potongan tidak valid.'; end if;
  select payroll_receipt_id into linked_receipt_id
  from public.organization_finance_deductions
  where id = p_deduction_id and organization_id = current_user_id;
  if linked_receipt_id is not null then
    select * into receipt_row from public.organization_payroll_receipts
    where id = linked_receipt_id and organization_id = current_user_id for update;
  end if;
  select * into deduction_row from public.organization_finance_deductions
  where id = p_deduction_id and organization_id = current_user_id for update;
  if not found then raise exception 'Potongan tidak ditemukan.'; end if;
  if deduction_row.status = 'pending' then
    update public.organization_finance_deductions
    set title = btrim(p_title), amount = p_amount
    where id = p_deduction_id;
    return;
  end if;
  if deduction_row.status <> 'applied' or deduction_row.payroll_receipt_id is null
    or deduction_row.payroll_receipt_id <> linked_receipt_id or receipt_row.id is null then
    raise exception 'Potongan tidak dapat diedit.';
  end if;
  delta_amount := p_amount - deduction_row.amount;
  if receipt_row.net_salary - delta_amount < 0 then
    raise exception 'Nominal potongan melebihi gaji bersih nota.';
  end if;
  update public.organization_payroll_receipts
  set deduction_total = deduction_total + delta_amount,
      net_salary = net_salary - delta_amount
  where id = receipt_row.id;
  update public.organization_finance_deductions
  set title = btrim(p_title), amount = p_amount
  where id = p_deduction_id;
end;
$$;

create or replace function public.finance_delete_deduction(p_deduction_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  current_user_id uuid := auth.uid();
  deduction_row public.organization_finance_deductions%rowtype;
  receipt_row public.organization_payroll_receipts%rowtype;
  linked_receipt_id uuid;
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  select payroll_receipt_id into linked_receipt_id
  from public.organization_finance_deductions
  where id = p_deduction_id and organization_id = current_user_id;
  if linked_receipt_id is not null then
    select * into receipt_row from public.organization_payroll_receipts
    where id = linked_receipt_id and organization_id = current_user_id for update;
  end if;
  select * into deduction_row from public.organization_finance_deductions
  where id = p_deduction_id and organization_id = current_user_id for update;
  if not found then raise exception 'Potongan tidak ditemukan.'; end if;
  if deduction_row.status = 'applied'
    and deduction_row.payroll_receipt_id = linked_receipt_id
    and receipt_row.id is not null then
    update public.organization_payroll_receipts
    set deduction_total = deduction_total - deduction_row.amount,
        net_salary = net_salary + deduction_row.amount
    where id = receipt_row.id;
  elsif deduction_row.status <> 'pending' then
    raise exception 'Potongan tidak dapat dihapus.';
  end if;
  delete from public.organization_finance_deductions where id = p_deduction_id;
end;
$$;

create or replace function public.finance_update_savings(
  p_transaction_id uuid, p_type text, p_amount numeric, p_description text default ''
)
returns void language plpgsql security definer set search_path = '' as $$
declare
  current_user_id uuid := auth.uid();
  entry public.organization_savings_transactions%rowtype;
  resulting_balance numeric(14, 2);
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  select * into entry from public.organization_savings_transactions
  where id = p_transaction_id and organization_id = current_user_id for update;
  if not found or entry.source <> 'manual' then raise exception 'Transaksi otomatis dari nota tidak dapat diubah di sini.'; end if;
  if p_type not in ('deposit', 'withdrawal') or p_amount is null or p_amount <= 0 then
    raise exception 'Jenis dan nominal simpanan tidak valid.';
  end if;
  perform pg_advisory_xact_lock(hashtext(entry.member_id::text));
  select coalesce(sum(case when transaction_type = 'deposit' then amount else -amount end), 0)
    into resulting_balance from public.organization_savings_transactions
    where organization_id = current_user_id and member_id = entry.member_id;
  resulting_balance := resulting_balance
    - case when entry.transaction_type = 'deposit' then entry.amount else -entry.amount end
    + case when p_type = 'deposit' then p_amount else -p_amount end;
  if resulting_balance < 0 then raise exception 'Saldo simpanan tidak mencukupi.'; end if;
  update public.organization_savings_transactions
  set transaction_type = p_type, amount = p_amount,
      description = left(coalesce(btrim(p_description), ''), 240)
  where id = p_transaction_id;
end;
$$;

create or replace function public.finance_delete_savings(p_transaction_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  current_user_id uuid := auth.uid();
  entry public.organization_savings_transactions%rowtype;
  resulting_balance numeric(14, 2);
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  select * into entry from public.organization_savings_transactions
  where id = p_transaction_id and organization_id = current_user_id for update;
  if not found or entry.source <> 'manual' then raise exception 'Transaksi otomatis dari nota tidak dapat dihapus di sini.'; end if;
  perform pg_advisory_xact_lock(hashtext(entry.member_id::text));
  select coalesce(sum(case when transaction_type = 'deposit' then amount else -amount end), 0)
    into resulting_balance from public.organization_savings_transactions
    where organization_id = current_user_id and member_id = entry.member_id;
  resulting_balance := resulting_balance
    - case when entry.transaction_type = 'deposit' then entry.amount else -entry.amount end;
  if resulting_balance < 0 then raise exception 'Transaksi ini sudah digunakan; saldo tidak mencukupi untuk menghapusnya.'; end if;
  delete from public.organization_savings_transactions where id = p_transaction_id;
end;
$$;

create or replace function public.finance_update_loan(
  p_loan_id uuid, p_principal_amount numeric, p_purpose text default ''
)
returns void language plpgsql security definer set search_path = '' as $$
declare
  current_user_id uuid := auth.uid();
  loan_row public.organization_finance_loans%rowtype;
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  if p_principal_amount is null or p_principal_amount <= 0 then raise exception 'Pokok pinjaman harus lebih dari nol.'; end if;
  select * into loan_row from public.organization_finance_loans
  where id = p_loan_id and organization_id = current_user_id for update;
  if not found then raise exception 'Pinjaman tidak ditemukan.'; end if;
  if exists (select 1 from public.organization_loan_transactions where loan_id = p_loan_id and transaction_type = 'repayment') then
    if p_principal_amount <> loan_row.principal_amount then
      raise exception 'Pokok pinjaman tidak dapat diubah setelah memiliki angsuran. Keterangan tetap dapat diedit.';
    end if;
    update public.organization_finance_loans
    set purpose = left(coalesce(btrim(p_purpose), ''), 240), updated_at = now()
    where id = p_loan_id;
    return;
  end if;
  update public.organization_finance_loans
  set principal_amount = p_principal_amount, outstanding_amount = p_principal_amount,
      purpose = left(coalesce(btrim(p_purpose), ''), 240), status = 'active', updated_at = now()
  where id = p_loan_id;
  update public.organization_loan_transactions set amount = p_principal_amount
  where loan_id = p_loan_id and transaction_type = 'disbursement';
end;
$$;

create or replace function public.finance_delete_loan(p_loan_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare current_user_id uuid := auth.uid();
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  if exists (
    select 1 from public.organization_loan_transactions
    where loan_id = p_loan_id and transaction_type = 'repayment'
      and payroll_receipt_id is not null
  ) then
    raise exception 'Hapus nota gajian terkait terlebih dahulu agar riwayat tetap konsisten.';
  end if;
  delete from public.organization_finance_loans
  where id = p_loan_id and organization_id = current_user_id;
  if not found then raise exception 'Pinjaman tidak ditemukan.'; end if;
end;
$$;

create or replace function public.finance_update_loan_repayment(
  p_transaction_id uuid, p_amount numeric, p_description text default ''
)
returns void language plpgsql security definer set search_path = '' as $$
declare
  current_user_id uuid := auth.uid();
  entry public.organization_loan_transactions%rowtype;
  loan_row public.organization_finance_loans%rowtype;
  available_amount numeric(14, 2);
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  if p_amount is null or p_amount <= 0 then raise exception 'Nominal angsuran harus lebih dari nol.'; end if;
  select * into entry from public.organization_loan_transactions
  where id = p_transaction_id and organization_id = current_user_id for update;
  if not found or entry.transaction_type <> 'repayment' or entry.payroll_receipt_id is not null then
    raise exception 'Angsuran otomatis dikelola melalui nota gajian.';
  end if;
  select * into loan_row from public.organization_finance_loans where id = entry.loan_id for update;
  available_amount := loan_row.outstanding_amount + entry.amount;
  if p_amount > available_amount then raise exception 'Angsuran melebihi sisa pinjaman.'; end if;
  update public.organization_finance_loans
  set outstanding_amount = available_amount - p_amount,
      status = case when available_amount - p_amount = 0 then 'paid' else 'active' end,
      updated_at = now()
  where id = entry.loan_id;
  update public.organization_loan_transactions
  set amount = p_amount, description = left(coalesce(btrim(p_description), ''), 240)
  where id = p_transaction_id;
end;
$$;

create or replace function public.finance_delete_loan_repayment(p_transaction_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  current_user_id uuid := auth.uid();
  entry public.organization_loan_transactions%rowtype;
begin
  if current_user_id is null or public.sawitq_current_role() not in ('kelompok', 'kud') then
    raise exception 'Keuangan hanya dapat dikelola oleh akun Kelompok atau KUD.';
  end if;
  select * into entry from public.organization_loan_transactions
  where id = p_transaction_id and organization_id = current_user_id for update;
  if not found or entry.transaction_type <> 'repayment' or entry.payroll_receipt_id is not null then
    raise exception 'Angsuran otomatis dikelola melalui nota gajian.';
  end if;
  update public.organization_finance_loans
  set outstanding_amount = outstanding_amount + entry.amount,
      status = 'active', updated_at = now()
  where id = entry.loan_id and organization_id = current_user_id;
  delete from public.organization_loan_transactions where id = p_transaction_id;
end;
$$;

revoke all on function public.finance_update_payroll_receipt(uuid, date, date, numeric, uuid[], numeric, uuid, numeric) from public, anon;
revoke all on function public.finance_delete_payroll_receipt(uuid) from public, anon;
revoke all on function public.finance_update_deduction(uuid, text, numeric) from public, anon;
revoke all on function public.finance_delete_deduction(uuid) from public, anon;
revoke all on function public.finance_update_savings(uuid, text, numeric, text) from public, anon;
revoke all on function public.finance_delete_savings(uuid) from public, anon;
revoke all on function public.finance_update_loan(uuid, numeric, text) from public, anon;
revoke all on function public.finance_delete_loan(uuid) from public, anon;
revoke all on function public.finance_update_loan_repayment(uuid, numeric, text) from public, anon;
revoke all on function public.finance_delete_loan_repayment(uuid) from public, anon;
grant execute on function public.finance_update_payroll_receipt(uuid, date, date, numeric, uuid[], numeric, uuid, numeric) to authenticated;
grant execute on function public.finance_delete_payroll_receipt(uuid) to authenticated;
grant execute on function public.finance_update_deduction(uuid, text, numeric) to authenticated;
grant execute on function public.finance_delete_deduction(uuid) to authenticated;
grant execute on function public.finance_update_savings(uuid, text, numeric, text) to authenticated;
grant execute on function public.finance_delete_savings(uuid) to authenticated;
grant execute on function public.finance_update_loan(uuid, numeric, text) to authenticated;
grant execute on function public.finance_delete_loan(uuid) to authenticated;
grant execute on function public.finance_update_loan_repayment(uuid, numeric, text) to authenticated;
grant execute on function public.finance_delete_loan_repayment(uuid) to authenticated;
