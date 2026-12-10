import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../../auth/models/user_profile.dart';
import '../../organization_members/data/organization_member_repository.dart';
import '../../organization_members/models/organization_member.dart';
import '../../shared/utils/number_format.dart';
import '../data/finance_repository.dart';
import '../models/finance_records.dart';
import '../services/payroll_receipt_service.dart';

class FinancePayrollPage extends StatefulWidget {
  const FinancePayrollPage({required this.profile, super.key});

  final UserProfile profile;

  @override
  State<FinancePayrollPage> createState() => _FinancePayrollPageState();
}

class _FinancePayrollPageState extends State<FinancePayrollPage> {
  late final FinanceRepository _financeRepository;
  late final OrganizationMemberRepository _memberRepository;
  List<OrganizationMember> _members = const [];
  List<FinanceDeduction> _deductions = const [];
  List<FinanceLoan> _loans = const [];
  List<PayrollReceipt> _receipts = const [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final client = Supabase.instance.client;
    _financeRepository = FinanceRepository(client);
    _memberRepository = OrganizationMemberRepository(client);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _memberRepository.fetchForOrganization(widget.profile.id),
        _financeRepository.fetchPayrollReceipts(widget.profile.id),
        _financeRepository.fetchDeductions(widget.profile.id),
        _financeRepository.fetchLoans(widget.profile.id),
      ]);
      if (!mounted) return;
      setState(() {
        _members = results[0] as List<OrganizationMember>;
        _receipts = results[1] as List<PayrollReceipt>;
        _deductions = results[2] as List<FinanceDeduction>;
        _loans = results[3] as List<FinanceLoan>;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Data gajian belum dapat dimuat. Pastikan migration Keuangan sudah diterapkan.';
      });
      debugPrint('Load payroll page failed: $error');
    }
  }

  Future<void> _createReceipt() async {
    if (_members.isEmpty) {
      _message('Tambahkan anggota terlebih dahulu.', isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _PayrollFormDialog(
          members: _members,
          receipts: _receipts,
          deductions: _deductions.where((item) => item.isPending).toList(),
          loans: _loans.where((loan) => loan.isActive).toList(),
          onSave: (draft) => _financeRepository.createPayrollReceipt(
            memberId: draft.memberId,
            periodStart: draft.periodStart,
            periodEnd: draft.periodEnd,
            grossSalary: draft.grossSalary,
            deductionIds: draft.deductionIds,
            savingsContribution: draft.savingsContribution,
            loanId: draft.loanId,
            loanRepayment: draft.loanRepayment,
          ),
        ),
      );
      if (saved == true && mounted) {
        await _load();
        if (mounted) _message('Nota gajian berhasil dibuat.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editReceipt(PayrollReceipt receipt) async {
    setState(() => _saving = true);
    try {
      final linkedRepayment = await _financeRepository
          .fetchPayrollLoanRepayment(receipt.id);
      if (!mounted) return;
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _PayrollFormDialog(
          members: _members,
          receipts: _receipts,
          initial: receipt,
          initialLoanId: linkedRepayment?.loanId,
          deductions: _deductions
              .where(
                (item) => item.isPending || item.payrollReceiptId == receipt.id,
              )
              .toList(),
          loans: _loans
              .where(
                (loan) => loan.isActive || loan.id == linkedRepayment?.loanId,
              )
              .toList(),
          onSave: (draft) => _financeRepository.updatePayrollReceipt(
            receiptId: receipt.id,
            periodStart: draft.periodStart,
            periodEnd: draft.periodEnd,
            grossSalary: draft.grossSalary,
            deductionIds: draft.deductionIds,
            savingsContribution: draft.savingsContribution,
            loanId: draft.loanId,
            loanRepayment: draft.loanRepayment,
          ),
        ),
      );
      if (saved == true && mounted) {
        await _load();
        if (mounted) _message('Nota gajian berhasil diperbarui.');
      }
    } catch (error) {
      if (mounted) _message('Nota belum dapat diedit: $error', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteReceipt(PayrollReceipt receipt) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(
          Icons.receipt_long_outlined,
          color: SawitQColors.orangeDark,
        ),
        title: const Text('Hapus nota gajian?'),
        content: Text(
          'Nota ${receipt.memberName} untuk ${_date(receipt.periodStart)}–${_date(receipt.periodEnd)} akan dihapus. Potongan kembali ke daftar pending dan saldo simpan pinjam disesuaikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: SawitQColors.orangeDark,
            ),
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Hapus nota'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runPayrollAction(
      () => _financeRepository.deletePayrollReceipt(receipt.id),
      'Nota dihapus. Potongan dan saldo terkait sudah disesuaikan.',
    );
  }

  Future<void> _runPayrollAction(
    Future<void> Function() action,
    String success,
  ) async {
    setState(() => _saving = true);
    try {
      await action();
      await _load();
      if (mounted) _message(success);
    } catch (error) {
      if (mounted) _message('Perubahan gagal: $error', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String value, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(value),
          backgroundColor: isError ? const Color(0xFF9B2C2C) : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _saving ? null : _createReceipt,
      icon: const Icon(Icons.add),
      label: const Text('Buat nota gajian'),
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 92),
        children: [
          const Text(
            'Gajian anggota',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 5),
          const Text(
            'Buat nota gaji bersih dengan potongan, simpanan, dan angsuran pinjaman terhubung.',
            style: TextStyle(color: SawitQColors.mutedText, fontSize: 13),
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            _MessagePanel(
              text: _error!,
              action: TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            )
          else if (_receipts.isEmpty)
            const _MessagePanel(
              text:
                  'Belum ada nota gajian. Tekan tombol di bawah untuk membuat nota pertama.',
            )
          else ...[
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: SawitQColors.paleGreen,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.receipt_long_outlined,
                    color: SawitQColors.forest,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${_receipts.length} nota gajian tersimpan',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    'Rp ${formatThousands(_receipts.fold<double>(0, (total, item) => total + item.netSalary))}',
                    style: const TextStyle(
                      color: SawitQColors.forest,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Riwayat nota',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            ..._receipts.map(
              (receipt) => Card(
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: SawitQColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => _PayrollReceiptPage(
                            profile: widget.profile,
                            receipt: receipt,
                          ),
                        ),
                      ),
                      leading: const CircleAvatar(
                        backgroundColor: SawitQColors.paleGreen,
                        child: Icon(
                          Icons.receipt_long,
                          color: SawitQColors.forest,
                        ),
                      ),
                      title: Text(
                        receipt.memberName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${_date(receipt.periodStart)} - ${_date(receipt.periodEnd)} · Potongan ${_money(receipt.deductionTotal)}',
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'Gaji bersih',
                            style: TextStyle(fontSize: 10),
                          ),
                          Text(
                            _money(receipt.netSalary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: SawitQColors.forest,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _saving
                                  ? null
                                  : () => _editReceipt(receipt),
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: const Text('Edit nota'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: SawitQColors.forest,
                                side: const BorderSide(
                                  color: SawitQColors.border,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _saving
                                  ? null
                                  : () => _deleteReceipt(receipt),
                              icon: const Icon(Icons.delete_outline, size: 18),
                              label: const Text('Hapus nota'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: SawitQColors.orangeDark,
                                side: const BorderSide(
                                  color: Color(0xFFF1D6C9),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _PayrollDraft {
  const _PayrollDraft({
    required this.memberId,
    required this.periodStart,
    required this.periodEnd,
    required this.grossSalary,
    required this.deductionIds,
    required this.savingsContribution,
    required this.loanId,
    required this.loanRepayment,
  });

  final String memberId;
  final DateTime periodStart;
  final DateTime periodEnd;
  final double grossSalary;
  final List<String> deductionIds;
  final double savingsContribution;
  final String? loanId;
  final double loanRepayment;
}

class _PayrollFormDialog extends StatefulWidget {
  const _PayrollFormDialog({
    required this.members,
    required this.receipts,
    required this.deductions,
    required this.loans,
    required this.onSave,
    this.initial,
    this.initialLoanId,
  });

  final List<OrganizationMember> members;
  final List<PayrollReceipt> receipts;
  final List<FinanceDeduction> deductions;
  final List<FinanceLoan> loans;
  final Future<void> Function(_PayrollDraft draft) onSave;
  final PayrollReceipt? initial;
  final String? initialLoanId;

  @override
  State<_PayrollFormDialog> createState() => _PayrollFormDialogState();
}

class _PayrollFormDialogState extends State<_PayrollFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _grossController;
  late final TextEditingController _savingsController;
  late final TextEditingController _loanController;
  final Set<String> _selectedDeductions = {};
  String? _memberId;
  String? _loanId;
  late DateTime _periodStart;
  late DateTime _periodEnd;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _grossController = TextEditingController(
      text: initial == null ? '' : formatThousands(initial.grossSalary),
    );
    _savingsController = TextEditingController(
      text: formatThousands(initial?.savingsContribution ?? 0),
    );
    _loanController = TextEditingController(
      text: formatThousands(initial?.loanRepayment ?? 0),
    );
    _memberId = initial?.memberId;
    _loanId = widget.initialLoanId;
    _periodStart =
        initial?.periodStart ??
        DateTime(DateTime.now().year, DateTime.now().month, 1);
    _periodEnd = initial?.periodEnd ?? DateTime.now();
    _selectedDeductions.addAll(
      widget.deductions
          .where((item) => item.payrollReceiptId == initial?.id)
          .map((item) => item.id),
    );
  }

  List<FinanceDeduction> get _memberDeductions =>
      widget.deductions.where((item) => item.memberId == _memberId).toList();

  List<FinanceLoan> get _memberLoans =>
      widget.loans.where((loan) => loan.memberId == _memberId).toList();

  double get _deductionTotal => _memberDeductions
      .where((item) => _selectedDeductions.contains(item.id))
      .fold<double>(0, (total, item) => total + item.amount);

  double get _gross => parseGroupedNumber(_grossController.text) ?? 0;
  double get _savings => parseGroupedNumber(_savingsController.text) ?? 0;
  double get _loanPayment => parseGroupedNumber(_loanController.text) ?? 0;
  double get _net => _gross - _deductionTotal - _savings - _loanPayment;

  bool get _hasDuplicatePeriod => widget.receipts.any(
    (receipt) =>
        receipt.id != widget.initial?.id &&
        receipt.memberId == _memberId &&
        receipt.periodStart.year == _periodStart.year &&
        receipt.periodStart.month == _periodStart.month &&
        receipt.periodStart.day == _periodStart.day &&
        receipt.periodEnd.year == _periodEnd.year &&
        receipt.periodEnd.month == _periodEnd.month &&
        receipt.periodEnd.day == _periodEnd.day,
  );

  FinanceLoan? get _selectedLoan {
    for (final loan in _memberLoans) {
      if (loan.id == _loanId) return loan;
    }
    return null;
  }

  @override
  void dispose() {
    _grossController.dispose();
    _savingsController.dispose();
    _loanController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool start}) async {
    final value = start ? _periodStart : _periodEnd;
    final date = await showDatePicker(
      context: context,
      initialDate: value,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    setState(() {
      if (start) {
        _periodStart = date;
        if (_periodEnd.isBefore(date)) _periodEnd = date;
      } else {
        _periodEnd = date;
      }
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _memberId == null) return;
    if (_periodEnd.isBefore(_periodStart)) {
      setState(
        () => _error = 'Tanggal akhir harus sama atau setelah tanggal mulai.',
      );
      return;
    }
    final selectedLoan = _selectedLoan;
    if (_loanPayment > 0 && selectedLoan == null) {
      setState(() => _error = 'Pilih pinjaman untuk mencatat angsuran.');
      return;
    }
    final editablePaymentCredit = widget.initialLoanId == selectedLoan?.id
        ? (widget.initial?.loanRepayment ?? 0)
        : 0;
    if (selectedLoan != null &&
        _loanPayment > selectedLoan.outstandingAmount + editablePaymentCredit) {
      setState(() => _error = 'Angsuran melebihi sisa pinjaman.');
      return;
    }
    if (_net < 0) {
      setState(
        () => _error = 'Potongan dan simpan pinjam melebihi gaji kotor.',
      );
      return;
    }
    if (_hasDuplicatePeriod) {
      setState(
        () => _error =
            'Anggota sudah memiliki satu nota untuk periode timbang ini.',
      );
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(
        _PayrollDraft(
          memberId: _memberId!,
          periodStart: _periodStart,
          periodEnd: _periodEnd,
          grossSalary: _gross,
          deductionIds: _selectedDeductions.toList(),
          savingsContribution: _savings,
          loanId: _loanPayment > 0 ? _loanId : null,
          loanRepayment: _loanPayment,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is PostgrestException
              ? error.message
              : error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.initial == null ? 'Buat nota gajian' : 'Edit nota gajian',
    ),
    content: SizedBox(
      width: 520,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _memberId,
                decoration: const InputDecoration(labelText: 'Anggota'),
                items: [
                  for (final member in widget.members)
                    DropdownMenuItem(
                      value: member.id,
                      child: Text(
                        '${member.name} · kebun ${member.farmNumber}',
                      ),
                    ),
                ],
                onChanged: widget.initial == null
                    ? (value) => setState(() {
                        _memberId = value;
                        _loanId = null;
                        _loanController.text = '0';
                        _selectedDeductions.clear();
                      })
                    : null,
                validator: (value) => value == null ? 'Pilih anggota' : null,
              ),
              const SizedBox(height: 12),
              const Text(
                'Periode timbang / gajian',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(start: true),
                      icon: const Icon(Icons.calendar_today_outlined, size: 16),
                      label: Text(_date(_periodStart)),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Text('s/d'),
                  ),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(start: false),
                      icon: const Icon(Icons.calendar_today_outlined, size: 16),
                      label: Text(_date(_periodEnd)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _grossController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [
                  ThousandsInputFormatter(allowDecimal: true),
                ],
                decoration: const InputDecoration(
                  labelText: 'Gaji kotor',
                  prefixText: 'Rp ',
                ),
                onChanged: (_) => setState(() {}),
                validator: (value) {
                  final amount = parseGroupedNumber(value ?? '');
                  return amount == null || amount < 0
                      ? 'Masukkan nominal gaji'
                      : null;
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Potongan',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text('Rp ${formatThousands(_deductionTotal)}'),
                ],
              ),
              if (_memberId == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('Pilih anggota untuk melihat potongan pending.'),
                )
              else if (_memberDeductions.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('Tidak ada potongan yang menunggu gajian.'),
                )
              else
                ..._memberDeductions.map(
                  (item) => CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _selectedDeductions.contains(item.id),
                    title: Text(item.title),
                    subtitle: Text('Rp ${formatThousands(item.amount)}'),
                    onChanged: (selected) => setState(() {
                      if (selected == true) {
                        _selectedDeductions.add(item.id);
                      } else {
                        _selectedDeductions.remove(item.id);
                      }
                    }),
                  ),
                ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _savingsController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [
                  ThousandsInputFormatter(allowDecimal: true),
                ],
                decoration: const InputDecoration(
                  labelText: 'Simpanan dipotong dari gaji',
                  prefixText: 'Rp ',
                ),
                onChanged: (_) => setState(() {}),
                validator: (value) {
                  final amount = parseGroupedNumber(value ?? '');
                  return amount == null || amount < 0
                      ? 'Nominal simpanan tidak valid'
                      : null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _loanId,
                decoration: const InputDecoration(
                  labelText: 'Pinjaman untuk angsuran (opsional)',
                ),
                items: [
                  const DropdownMenuItem<String>(
                    value: null,
                    child: Text('Tidak ada angsuran'),
                  ),
                  for (final loan in _memberLoans)
                    DropdownMenuItem(
                      value: loan.id,
                      child: Text(
                        'Sisa Rp ${formatThousands(loan.outstandingAmount + (widget.initialLoanId == loan.id ? (widget.initial?.loanRepayment ?? 0) : 0))}',
                      ),
                    ),
                ],
                onChanged: (value) => setState(() {
                  _loanId = value;
                  if (value == null) _loanController.text = '0';
                }),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _loanController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [
                  ThousandsInputFormatter(allowDecimal: true),
                ],
                decoration: const InputDecoration(
                  labelText: 'Angsuran pinjaman',
                  prefixText: 'Rp ',
                ),
                onChanged: (_) => setState(() {}),
                validator: (value) {
                  final amount = parseGroupedNumber(value ?? '');
                  final loan = _selectedLoan;
                  if (amount == null || amount < 0) {
                    return 'Nominal angsuran tidak valid';
                  }
                  if (amount > 0 && loan == null) {
                    return 'Pilih pinjaman aktif';
                  }
                  final editablePaymentCredit = widget.initialLoanId == loan?.id
                      ? (widget.initial?.loanRepayment ?? 0)
                      : 0;
                  if (loan != null &&
                      amount > loan.outstandingAmount + editablePaymentCredit) {
                    return 'Melebihi sisa pinjaman';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: _net < 0 || _hasDuplicatePeriod
                      ? const Color(0xFFFFE9E7)
                      : SawitQColors.paleGreen,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Gaji bersih diterima',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      'Rp ${formatThousands(_net < 0 ? 0 : _net)}',
                      style: const TextStyle(
                        color: SawitQColors.forest,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
              if (_saving) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(),
              ],
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Batal'),
      ),
      FilledButton.icon(
        onPressed: _saving ? null : _submit,
        icon: Icon(
          widget.initial == null
              ? Icons.receipt_long_outlined
              : Icons.save_outlined,
        ),
        label: Text(
          widget.initial == null ? 'Simpan nota' : 'Simpan perubahan',
        ),
      ),
    ],
  );
}

class _PayrollReceiptPage extends StatefulWidget {
  const _PayrollReceiptPage({required this.profile, required this.receipt});
  final UserProfile profile;
  final PayrollReceipt receipt;

  @override
  State<_PayrollReceiptPage> createState() => _PayrollReceiptPageState();
}

class _PayrollReceiptPageState extends State<_PayrollReceiptPage> {
  late final FinanceRepository _repository;
  List<FinanceDeduction> _deductions = const [];
  bool _loading = true;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _repository = FinanceRepository(Supabase.instance.client);
    _loadDeductions();
  }

  Future<void> _loadDeductions() async {
    try {
      final result = await _repository.fetchDeductionsForReceipt(
        widget.receipt.id,
      );
      if (mounted) {
        setState(() {
          _deductions = result;
          _loading = false;
        });
      }
    } catch (error) {
      debugPrint('Load receipt deductions failed: $error');
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<List<int>> _pdfBytes() => PayrollReceiptService.buildPdf(
    organizationName: widget.profile.organizationName.isEmpty
        ? widget.profile.role.label
        : widget.profile.organizationName,
    receipt: widget.receipt,
    deductions: _deductions,
  );

  Future<void> _print() async {
    setState(() => _working = true);
    try {
      final bytes = await _pdfBytes();
      await Printing.layoutPdf(
        onLayout: (_) async => Uint8List.fromList(bytes),
        name: PayrollReceiptService.fileName(widget.receipt),
      );
    } catch (error) {
      _message('Nota belum dapat dicetak: $error', isError: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _share() async {
    setState(() => _working = true);
    try {
      final bytes = await _pdfBytes();
      final name = PayrollReceiptService.fileName(widget.receipt);
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(bytes),
              mimeType: 'application/pdf',
              name: name,
            ),
          ],
          fileNameOverrides: [name],
          subject: 'Nota gajian ${widget.receipt.memberName}',
          text: 'Nota gajian SawitQ · ${widget.receipt.memberName}',
          downloadFallbackEnabled: true,
        ),
      );
    } catch (error) {
      _message('Nota belum dapat dibagikan: $error', isError: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _message(String text, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: isError ? const Color(0xFF9B2C2C) : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final receipt = widget.receipt;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nota gajian'),
        actions: [
          IconButton(
            tooltip: 'Cetak PDF',
            onPressed: _working ? null : _print,
            icon: const Icon(Icons.print_outlined),
          ),
          IconButton(
            tooltip: 'Bagikan PDF',
            onPressed: _working ? null : _share,
            icon: const Icon(Icons.share_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [SawitQColors.forest, SawitQColors.leaf],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'GAJI BERSIH DITERIMA',
                  style: TextStyle(color: Color(0xFFDCE9DF)),
                ),
                const SizedBox(height: 4),
                Text(
                  _money(receipt.netSalary),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '${receipt.memberName} · Kebun ${receipt.farmNumber}',
                  style: const TextStyle(color: Colors.white),
                ),
                Text(
                  'Periode ${_date(receipt.periodStart)} - ${_date(receipt.periodEnd)}',
                  style: const TextStyle(color: Color(0xFFDCE9DF)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Rincian pembayaran',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          _ReceiptRow(label: 'Gaji kotor', amount: receipt.grossSalary),
          _ReceiptRow(
            label: 'Total potongan',
            amount: receipt.deductionTotal,
            negative: true,
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            ..._deductions.map(
              (deduction) => _ReceiptRow(
                label: '  ${deduction.title}',
                amount: deduction.amount,
                negative: true,
              ),
            ),
          _ReceiptRow(
            label: 'Simpanan anggota',
            amount: receipt.savingsContribution,
            negative: true,
          ),
          _ReceiptRow(
            label: 'Angsuran pinjaman',
            amount: receipt.loanRepayment,
            negative: true,
          ),
          const Divider(height: 26),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Gaji bersih',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                _money(receipt.netSalary),
                style: const TextStyle(
                  fontSize: 17,
                  color: SawitQColors.forest,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (_working) ...[
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
          ],
        ],
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({
    required this.label,
    required this.amount,
    this.negative = false,
  });
  final String label;
  final double amount;
  final bool negative;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text('${negative ? '- ' : ''}${_money(amount)}'),
      ],
    ),
  );
}

class _MessagePanel extends StatelessWidget {
  const _MessagePanel({required this.text, this.action});
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: SawitQColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Text(text), if (action != null) action!],
    ),
  );
}

String _money(num value) => 'Rp ${formatThousands(value)}';
String _date(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
