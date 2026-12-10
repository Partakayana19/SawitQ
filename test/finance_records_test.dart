import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/features/finance/models/finance_records.dart';

void main() {
  const member = {'member_name': 'Siti', 'farm_number': 'K-17'};

  test('payroll receipt parser keeps net pay and integrated deductions', () {
    final receipt = PayrollReceipt.fromMap({
      'id': 'receipt-1',
      'member_id': 'member-1',
      'member': member,
      'period_start': '2026-12-01',
      'period_end': '2026-12-07',
      'gross_salary': '2500000.00',
      'deduction_total': '150000.00',
      'savings_contribution': '100000.00',
      'loan_repayment': '250000.00',
      'net_salary': '2000000.00',
      'created_at': '2026-12-09T08:00:00Z',
    });

    expect(receipt.memberName, 'Siti');
    expect(receipt.farmNumber, 'K-17');
    expect(receipt.grossSalary, 2500000);
    expect(receipt.deductionTotal, 150000);
    expect(receipt.savingsContribution, 100000);
    expect(receipt.loanRepayment, 250000);
    expect(receipt.netSalary, 2000000);
  });

  test('loan parser converts numeric strings and marks active balance', () {
    final loan = FinanceLoan.fromMap({
      'id': 'loan-1',
      'member_id': 'member-1',
      'member': member,
      'principal_amount': '1000000.00',
      'outstanding_amount': 750000,
      'purpose': 'Biaya pupuk',
      'status': 'active',
      'created_at': '2026-12-09T08:00:00Z',
    });

    expect(loan.memberName, 'Siti');
    expect(loan.principalAmount, 1000000);
    expect(loan.outstandingAmount, 750000);
    expect(loan.isActive, isTrue);
  });

  test('deduction parser distinguishes pending from applied payroll items', () {
    final deduction = FinanceDeduction.fromMap({
      'id': 'deduction-1',
      'member_id': 'member-1',
      'member': member,
      'title': 'Iuran kelompok',
      'amount': '50000',
      'status': 'pending',
      'created_at': '2026-12-09T08:00:00Z',
      'payroll_receipt_id': null,
    });

    expect(deduction.memberName, 'Siti');
    expect(deduction.amount, 50000);
    expect(deduction.isPending, isTrue);
  });
}
