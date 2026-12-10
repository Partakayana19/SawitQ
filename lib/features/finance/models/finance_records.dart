class FinanceDeduction {
  const FinanceDeduction({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.title,
    required this.amount,
    required this.status,
    required this.createdAt,
    this.payrollReceiptId,
  });

  final String id;
  final String memberId;
  final String memberName;
  final String title;
  final double amount;
  final String status;
  final DateTime createdAt;
  final String? payrollReceiptId;

  bool get isPending => status == 'pending';

  factory FinanceDeduction.fromMap(Map<String, dynamic> map) {
    final member = _joinedMember(map['member']);
    return FinanceDeduction(
      id: map['id'] as String,
      memberId: map['member_id'] as String,
      memberName: member['member_name'] as String? ?? 'Anggota',
      title: map['title'] as String,
      amount: _asDouble(map['amount']),
      status: map['status'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      payrollReceiptId: map['payroll_receipt_id'] as String?,
    );
  }
}

class FinanceLoan {
  const FinanceLoan({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.principalAmount,
    required this.outstandingAmount,
    required this.purpose,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String memberId;
  final String memberName;
  final double principalAmount;
  final double outstandingAmount;
  final String purpose;
  final String status;
  final DateTime createdAt;

  bool get isActive => status == 'active';

  factory FinanceLoan.fromMap(Map<String, dynamic> map) {
    final member = _joinedMember(map['member']);
    return FinanceLoan(
      id: map['id'] as String,
      memberId: map['member_id'] as String,
      memberName: member['member_name'] as String? ?? 'Anggota',
      principalAmount: _asDouble(map['principal_amount']),
      outstandingAmount: _asDouble(map['outstanding_amount']),
      purpose: map['purpose'] as String? ?? '',
      status: map['status'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}

class FinanceSavingsTransaction {
  const FinanceSavingsTransaction({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.type,
    required this.source,
    required this.amount,
    required this.description,
    required this.createdAt,
  });

  final String id;
  final String memberId;
  final String memberName;
  final String type;
  final String source;
  final double amount;
  final String description;
  final DateTime createdAt;

  bool get isDeposit => type == 'deposit';

  factory FinanceSavingsTransaction.fromMap(Map<String, dynamic> map) {
    final member = _joinedMember(map['member']);
    return FinanceSavingsTransaction(
      id: map['id'] as String,
      memberId: map['member_id'] as String,
      memberName: member['member_name'] as String? ?? 'Anggota',
      type: map['transaction_type'] as String,
      source: map['source'] as String,
      amount: _asDouble(map['amount']),
      description: map['description'] as String? ?? '',
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}

class FinanceLoanTransaction {
  const FinanceLoanTransaction({
    required this.id,
    required this.loanId,
    required this.memberId,
    required this.memberName,
    required this.type,
    required this.amount,
    required this.description,
    required this.createdAt,
    this.payrollReceiptId,
  });

  final String id;
  final String loanId;
  final String memberId;
  final String memberName;
  final String type;
  final double amount;
  final String description;
  final DateTime createdAt;
  final String? payrollReceiptId;

  bool get isRepayment => type == 'repayment';

  factory FinanceLoanTransaction.fromMap(Map<String, dynamic> map) {
    final loan = _joinedMember(map['loan']);
    final member = _joinedMember(loan['member']);
    return FinanceLoanTransaction(
      id: map['id'] as String,
      loanId: map['loan_id'] as String,
      memberId: loan['member_id'] as String? ?? '',
      memberName: member['member_name'] as String? ?? 'Anggota',
      type: map['transaction_type'] as String,
      amount: _asDouble(map['amount']),
      description: map['description'] as String? ?? '',
      createdAt: DateTime.parse(map['created_at'] as String),
      payrollReceiptId: map['payroll_receipt_id'] as String?,
    );
  }
}

class PayrollReceipt {
  const PayrollReceipt({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.farmNumber,
    required this.periodStart,
    required this.periodEnd,
    required this.grossSalary,
    required this.deductionTotal,
    required this.savingsContribution,
    required this.loanRepayment,
    required this.netSalary,
    required this.createdAt,
  });

  final String id;
  final String memberId;
  final String memberName;
  final String farmNumber;
  final DateTime periodStart;
  final DateTime periodEnd;
  final double grossSalary;
  final double deductionTotal;
  final double savingsContribution;
  final double loanRepayment;
  final double netSalary;
  final DateTime createdAt;

  factory PayrollReceipt.fromMap(Map<String, dynamic> map) {
    final member = _joinedMember(map['member']);
    return PayrollReceipt(
      id: map['id'] as String,
      memberId: map['member_id'] as String,
      memberName: member['member_name'] as String? ?? 'Anggota',
      farmNumber: member['farm_number'] as String? ?? '-',
      periodStart: DateTime.parse(map['period_start'] as String),
      periodEnd: DateTime.parse(map['period_end'] as String),
      grossSalary: _asDouble(map['gross_salary']),
      deductionTotal: _asDouble(map['deduction_total']),
      savingsContribution: _asDouble(map['savings_contribution']),
      loanRepayment: _asDouble(map['loan_repayment']),
      netSalary: _asDouble(map['net_salary']),
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}

Map<String, dynamic> _joinedMember(dynamic value) {
  if (value is List && value.isNotEmpty && value.first is Map) {
    return Map<String, dynamic>.from(value.first as Map);
  }
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

double _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.parse(value);
  throw FormatException('Nominal keuangan tidak valid: $value');
}
