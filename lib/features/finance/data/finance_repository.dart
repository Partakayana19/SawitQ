import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/finance_records.dart';

class FinanceRepository {
  FinanceRepository(this._client);

  final SupabaseClient _client;

  Future<List<FinanceDeduction>> fetchDeductions(String organizationId) async {
    final rows = await _client
        .from('organization_finance_deductions')
        .select('*,member:organization_members(member_name,farm_number)')
        .eq('organization_id', organizationId)
        .order('created_at', ascending: false)
        .limit(300);
    return rows
        .map((row) => FinanceDeduction.fromMap(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<List<FinanceLoan>> fetchLoans(String organizationId) async {
    final rows = await _client
        .from('organization_finance_loans')
        .select('*,member:organization_members(member_name,farm_number)')
        .eq('organization_id', organizationId)
        .order('created_at', ascending: false)
        .limit(300);
    return rows
        .map((row) => FinanceLoan.fromMap(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<List<FinanceSavingsTransaction>> fetchSavingsTransactions(
    String organizationId,
  ) async {
    final rows = await _client
        .from('organization_savings_transactions')
        .select('*,member:organization_members(member_name,farm_number)')
        .eq('organization_id', organizationId)
        .order('created_at', ascending: false)
        .limit(300);
    return rows
        .map(
          (row) =>
              FinanceSavingsTransaction.fromMap(Map<String, dynamic>.from(row)),
        )
        .toList(growable: false);
  }

  Future<List<FinanceLoanTransaction>> fetchLoanTransactions(
    String organizationId,
  ) async {
    final rows = await _client
        .from('organization_loan_transactions')
        .select(
          '*,loan:organization_finance_loans(member_id,member:organization_members(member_name))',
        )
        .eq('organization_id', organizationId)
        .order('created_at', ascending: false)
        .limit(300);
    return rows
        .map(
          (row) =>
              FinanceLoanTransaction.fromMap(Map<String, dynamic>.from(row)),
        )
        .toList(growable: false);
  }

  Future<FinanceLoanTransaction?> fetchPayrollLoanRepayment(
    String receiptId,
  ) async {
    final row = await _client
        .from('organization_loan_transactions')
        .select(
          '*,loan:organization_finance_loans(member_id,member:organization_members(member_name))',
        )
        .eq('payroll_receipt_id', receiptId)
        .eq('transaction_type', 'repayment')
        .maybeSingle();
    return row == null
        ? null
        : FinanceLoanTransaction.fromMap(Map<String, dynamic>.from(row));
  }

  Future<List<PayrollReceipt>> fetchPayrollReceipts(
    String organizationId,
  ) async {
    final rows = await _client
        .from('organization_payroll_receipts')
        .select('*,member:organization_members(member_name,farm_number)')
        .eq('organization_id', organizationId)
        .order('created_at', ascending: false)
        .limit(300);
    return rows
        .map((row) => PayrollReceipt.fromMap(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<List<PayrollReceipt>> fetchPayrollForMember(String memberId) async {
    final rows = await _client
        .from('organization_payroll_receipts')
        .select('*,member:organization_members(member_name,farm_number)')
        .eq('member_id', memberId)
        .order('created_at', ascending: false)
        .limit(100);
    return rows
        .map((row) => PayrollReceipt.fromMap(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<List<FinanceLoan>> fetchLoansForMember(String memberId) async {
    final rows = await _client
        .from('organization_finance_loans')
        .select('*,member:organization_members(member_name,farm_number)')
        .eq('member_id', memberId)
        .order('created_at', ascending: false)
        .limit(100);
    return rows
        .map((row) => FinanceLoan.fromMap(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<List<FinanceSavingsTransaction>> fetchSavingsForMember(
    String memberId,
  ) async {
    final rows = await _client
        .from('organization_savings_transactions')
        .select('*,member:organization_members(member_name,farm_number)')
        .eq('member_id', memberId)
        .order('created_at', ascending: false)
        .limit(100);
    return rows
        .map(
          (row) =>
              FinanceSavingsTransaction.fromMap(Map<String, dynamic>.from(row)),
        )
        .toList(growable: false);
  }

  Future<List<FinanceDeduction>> fetchDeductionsForReceipt(
    String receiptId,
  ) async {
    final rows = await _client
        .from('organization_finance_deductions')
        .select('*,member:organization_members(member_name,farm_number)')
        .eq('payroll_receipt_id', receiptId)
        .order('created_at');
    return rows
        .map((row) => FinanceDeduction.fromMap(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<void> addDeduction({
    required String memberId,
    required String title,
    required double amount,
  }) async {
    await _client.rpc(
      'finance_add_deduction',
      params: {
        'p_member_id': memberId,
        'p_title': title.trim(),
        'p_amount': amount,
      },
    );
  }

  Future<int> addCommonDeduction({
    required String title,
    required double rate,
    required String basis,
    DateTime? periodStart,
    DateTime? periodEnd,
  }) async {
    final result = await _client.rpc(
      'finance_add_common_deduction',
      params: {
        'p_title': title.trim(),
        'p_rate': rate,
        'p_basis': basis,
        'p_period_start': periodStart == null ? null : _dateOnly(periodStart),
        'p_period_end': periodEnd == null ? null : _dateOnly(periodEnd),
      },
    );
    return (result as num).toInt();
  }

  Future<void> createLoan({
    required String memberId,
    required double principalAmount,
    required String purpose,
  }) async {
    await _client.rpc(
      'finance_create_loan',
      params: {
        'p_member_id': memberId,
        'p_principal_amount': principalAmount,
        'p_purpose': purpose.trim(),
      },
    );
  }

  Future<void> recordSavings({
    required String memberId,
    required String type,
    required double amount,
    required String description,
  }) async {
    await _client.rpc(
      'finance_record_savings',
      params: {
        'p_member_id': memberId,
        'p_transaction_type': type,
        'p_amount': amount,
        'p_description': description.trim(),
      },
    );
  }

  Future<void> recordLoanRepayment({
    required String loanId,
    required double amount,
    required String description,
  }) async {
    await _client.rpc(
      'finance_record_loan_repayment',
      params: {
        'p_loan_id': loanId,
        'p_amount': amount,
        'p_description': description.trim(),
      },
    );
  }

  Future<void> createPayrollReceipt({
    required String memberId,
    required DateTime periodStart,
    required DateTime periodEnd,
    required double grossSalary,
    required List<String> deductionIds,
    required double savingsContribution,
    required String? loanId,
    required double loanRepayment,
  }) async {
    await _client.rpc(
      'finance_create_payroll_receipt',
      params: {
        'p_member_id': memberId,
        'p_period_start': _dateOnly(periodStart),
        'p_period_end': _dateOnly(periodEnd),
        'p_gross_salary': grossSalary,
        'p_deduction_ids': deductionIds,
        'p_savings_contribution': savingsContribution,
        'p_loan_id': loanId,
        'p_loan_repayment': loanRepayment,
      },
    );
  }

  Future<void> updatePayrollReceipt({
    required String receiptId,
    required DateTime periodStart,
    required DateTime periodEnd,
    required double grossSalary,
    required List<String> deductionIds,
    required double savingsContribution,
    required String? loanId,
    required double loanRepayment,
  }) async {
    await _client.rpc(
      'finance_update_payroll_receipt',
      params: {
        'p_receipt_id': receiptId,
        'p_period_start': _dateOnly(periodStart),
        'p_period_end': _dateOnly(periodEnd),
        'p_gross_salary': grossSalary,
        'p_deduction_ids': deductionIds,
        'p_savings_contribution': savingsContribution,
        'p_loan_id': loanId,
        'p_loan_repayment': loanRepayment,
      },
    );
  }

  Future<void> deletePayrollReceipt(String receiptId) async => _client.rpc(
    'finance_delete_payroll_receipt',
    params: {'p_receipt_id': receiptId},
  );

  Future<void> updateDeduction({
    required String id,
    required String title,
    required double amount,
  }) async => _client.rpc(
    'finance_update_deduction',
    params: {'p_deduction_id': id, 'p_title': title.trim(), 'p_amount': amount},
  );

  Future<void> deleteDeduction(String id) async =>
      _client.rpc('finance_delete_deduction', params: {'p_deduction_id': id});

  Future<void> updateSavings({
    required String id,
    required String type,
    required double amount,
    required String description,
  }) async => _client.rpc(
    'finance_update_savings',
    params: {
      'p_transaction_id': id,
      'p_type': type,
      'p_amount': amount,
      'p_description': description.trim(),
    },
  );

  Future<void> deleteSavings(String id) async =>
      _client.rpc('finance_delete_savings', params: {'p_transaction_id': id});

  Future<void> updateLoan({
    required String id,
    required double principalAmount,
    required String purpose,
  }) async => _client.rpc(
    'finance_update_loan',
    params: {
      'p_loan_id': id,
      'p_principal_amount': principalAmount,
      'p_purpose': purpose.trim(),
    },
  );

  Future<void> deleteLoan(String id) async =>
      _client.rpc('finance_delete_loan', params: {'p_loan_id': id});

  Future<void> updateLoanRepayment({
    required String id,
    required double amount,
    required String description,
  }) async => _client.rpc(
    'finance_update_loan_repayment',
    params: {
      'p_transaction_id': id,
      'p_amount': amount,
      'p_description': description.trim(),
    },
  );

  Future<void> deleteLoanRepayment(String id) async => _client.rpc(
    'finance_delete_loan_repayment',
    params: {'p_transaction_id': id},
  );

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
