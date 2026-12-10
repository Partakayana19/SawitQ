import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../../auth/models/user_profile.dart';
import '../../organization_members/data/organization_member_repository.dart';
import '../../organization_members/models/organization_member.dart';
import '../../shared/utils/number_format.dart';
import '../data/finance_repository.dart';
import '../models/finance_records.dart';

class FinanceSavingsLoansPage extends StatefulWidget {
  const FinanceSavingsLoansPage({required this.profile, super.key});

  final UserProfile profile;

  @override
  State<FinanceSavingsLoansPage> createState() =>
      _FinanceSavingsLoansPageState();
}

class _FinanceSavingsLoansPageState extends State<FinanceSavingsLoansPage> {
  late final FinanceRepository _financeRepository;
  late final OrganizationMemberRepository _memberRepository;
  List<OrganizationMember> _members = const [];
  List<FinanceLoan> _loans = const [];
  List<FinanceSavingsTransaction> _transactions = const [];
  List<FinanceLoanTransaction> _loanTransactions = const [];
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
        _financeRepository.fetchLoans(widget.profile.id),
        _financeRepository.fetchSavingsTransactions(widget.profile.id),
        _financeRepository.fetchLoanTransactions(widget.profile.id),
      ]);
      if (!mounted) return;
      setState(() {
        _members = results[0] as List<OrganizationMember>;
        _loans = results[1] as List<FinanceLoan>;
        _transactions = results[2] as List<FinanceSavingsTransaction>;
        _loanTransactions = results[3] as List<FinanceLoanTransaction>;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Data simpan pinjam belum dapat dimuat. Pastikan migration Keuangan sudah diterapkan.';
      });
      debugPrint('Load savings and loans failed: $error');
    }
  }

  double get _savingsBalance => _transactions.fold<double>(
    0,
    (total, transaction) =>
        total +
        (transaction.isDeposit ? transaction.amount : -transaction.amount),
  );

  double get _activeLoanBalance => _loans
      .where((loan) => loan.isActive)
      .fold<double>(0, (total, loan) => total + loan.outstandingAmount);

  Future<void> _runAction(
    Future<void> Function() action,
    String success,
  ) async {
    setState(() => _saving = true);
    try {
      await action();
      await _load();
      if (mounted) _message(success);
    } catch (error) {
      if (mounted) _message(_errorText(error), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addSavings() async {
    if (_members.isEmpty) {
      _message('Tambahkan anggota terlebih dahulu.', isError: true);
      return;
    }
    final draft = await showDialog<_SavingsDraft>(
      context: context,
      builder: (_) => _SavingsDialog(members: _members),
    );
    if (draft == null || !mounted) return;
    await _runAction(
      () => _financeRepository.recordSavings(
        memberId: draft.memberId,
        type: draft.type,
        amount: draft.amount,
        description: draft.description,
      ),
      draft.type == 'deposit'
          ? 'Simpanan berhasil dicatat.'
          : 'Penarikan berhasil dicatat.',
    );
  }

  Future<void> _createLoan() async {
    if (_members.isEmpty) {
      _message('Tambahkan anggota terlebih dahulu.', isError: true);
      return;
    }
    final draft = await showDialog<_LoanDraft>(
      context: context,
      builder: (_) => _NewLoanDialog(members: _members),
    );
    if (draft == null || !mounted) return;
    await _runAction(
      () => _financeRepository.createLoan(
        memberId: draft.memberId,
        principalAmount: draft.amount,
        purpose: draft.purpose,
      ),
      'Pinjaman berhasil dicatat.',
    );
  }

  Future<void> _repayLoan() async {
    final activeLoans = _loans.where((loan) => loan.isActive).toList();
    if (activeLoans.isEmpty) {
      _message('Belum ada pinjaman aktif.', isError: true);
      return;
    }
    final draft = await showDialog<_RepaymentDraft>(
      context: context,
      builder: (_) => _RepaymentDialog(loans: activeLoans),
    );
    if (draft == null || !mounted) return;
    await _runAction(
      () => _financeRepository.recordLoanRepayment(
        loanId: draft.loanId,
        amount: draft.amount,
        description: draft.description,
      ),
      'Pembayaran pinjaman berhasil dicatat.',
    );
  }

  Future<void> _editSavings(FinanceSavingsTransaction item) async {
    final draft = await showDialog<_SavingsDraft>(
      context: context,
      builder: (_) => _SavingsDialog(members: _members, initial: item),
    );
    if (draft == null || !mounted) return;
    await _runAction(
      () => _financeRepository.updateSavings(
        id: item.id,
        type: draft.type,
        amount: draft.amount,
        description: draft.description,
      ),
      'Transaksi simpanan berhasil diperbarui.',
    );
  }

  Future<void> _deleteSavings(FinanceSavingsTransaction item) async {
    if (!await _confirmDelete(
      'Hapus transaksi simpanan?',
      'Saldo akan dihitung ulang setelah transaksi dihapus.',
    )) {
      return;
    }
    await _runAction(
      () => _financeRepository.deleteSavings(item.id),
      'Transaksi simpanan dihapus.',
    );
  }

  Future<void> _editLoan(FinanceLoan loan) async {
    final draft = await showDialog<_LoanDraft>(
      context: context,
      builder: (_) => _EditLoanDialog(
        loan: loan,
        hasRepayments: _loanTransactions.any(
          (item) => item.loanId == loan.id && item.isRepayment,
        ),
      ),
    );
    if (draft == null || !mounted) return;
    await _runAction(
      () => _financeRepository.updateLoan(
        id: loan.id,
        principalAmount: draft.amount,
        purpose: draft.purpose,
      ),
      'Data pinjaman berhasil diperbarui.',
    );
  }

  Future<void> _deleteLoan(FinanceLoan loan) async {
    if (!await _confirmDelete(
      'Hapus pinjaman?',
      'Riwayat angsuran manual ikut dihapus. Nota gajian yang masih terhubung harus dihapus lebih dahulu.',
    )) {
      return;
    }
    await _runAction(
      () => _financeRepository.deleteLoan(loan.id),
      'Pinjaman berhasil dihapus.',
    );
  }

  Future<void> _editRepayment(FinanceLoanTransaction item) async {
    final draft = await showDialog<_RepaymentDraft>(
      context: context,
      builder: (_) => _RepaymentDialog(
        loans: _loans
            .where((loan) => loan.isActive || loan.id == item.loanId)
            .toList(),
        initial: item,
      ),
    );
    if (draft == null || !mounted) return;
    await _runAction(
      () => _financeRepository.updateLoanRepayment(
        id: item.id,
        amount: draft.amount,
        description: draft.description,
      ),
      'Angsuran berhasil diperbarui.',
    );
  }

  Future<void> _deleteRepayment(FinanceLoanTransaction item) async {
    if (!await _confirmDelete(
      'Hapus angsuran?',
      'Sisa pinjaman akan bertambah kembali sesuai nominal angsuran.',
    )) {
      return;
    }
    await _runAction(
      () => _financeRepository.deleteLoanRepayment(item.id),
      'Angsuran dihapus dan saldo pinjaman disesuaikan.',
    );
  }

  Future<bool> _confirmDelete(String title, String detail) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(detail),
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
              label: const Text('Hapus'),
            ),
          ],
        ),
      ) ??
      false;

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

  String _errorText(Object error) => error is PostgrestException
      ? error.message
      : 'Transaksi belum dapat disimpan: $error';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            const Text(
              'Simpan pinjam anggota',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 5),
            const Text(
              'Catat saldo simpanan, pencairan pinjaman, dan pembayaran angsuran.',
              style: TextStyle(color: SawitQColors.mutedText, fontSize: 13),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _BalanceCard(
                    title: 'Total simpanan',
                    amount: _savingsBalance,
                    icon: Icons.savings_outlined,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _BalanceCard(
                    title: 'Sisa pinjaman',
                    amount: _activeLoanBalance,
                    icon: Icons.account_balance_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _saving ? null : _addSavings,
                  icon: const Icon(Icons.savings_outlined),
                  label: const Text('Catat simpanan'),
                ),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _createLoan,
                  icon: const Icon(Icons.add_card_outlined),
                  label: const Text('Pinjaman baru'),
                ),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _repayLoan,
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('Bayar pinjaman'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _InfoPanel(
                message: _error!,
                action: TextButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
              )
            else ...[
              const Text(
                'Daftar pinjaman',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (_loans.isEmpty)
                const _InfoPanel(message: 'Belum ada pinjaman aktif.')
              else
                ..._loans.map(
                  (loan) => _LoanCard(
                    loan: loan,
                    onEdit: () => _editLoan(loan),
                    onDelete: () => _deleteLoan(loan),
                  ),
                ),
              const SizedBox(height: 18),
              const Text(
                'Riwayat angsuran',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (_loanTransactions.where((item) => item.isRepayment).isEmpty)
                const _InfoPanel(message: 'Belum ada pembayaran angsuran.')
              else
                ..._loanTransactions
                    .where((item) => item.isRepayment)
                    .map(
                      (item) => _RepaymentCard(
                        item: item,
                        onEdit: item.payrollReceiptId == null
                            ? () => _editRepayment(item)
                            : null,
                        onDelete: item.payrollReceiptId == null
                            ? () => _deleteRepayment(item)
                            : null,
                      ),
                    ),
              const SizedBox(height: 18),
              const Text(
                'Riwayat simpanan',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (_transactions.isEmpty)
                const _InfoPanel(message: 'Belum ada transaksi simpanan.')
              else
                ..._transactions
                    .take(30)
                    .map(
                      (item) => _SavingsCard(
                        item,
                        onEdit: item.source == 'manual'
                            ? () => _editSavings(item)
                            : null,
                        onDelete: item.source == 'manual'
                            ? () => _deleteSavings(item)
                            : null,
                      ),
                    ),
            ],
            if (_saving) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.title,
    required this.amount,
    required this.icon,
  });
  final String title;
  final double amount;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 112),
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: SawitQColors.paleGreen,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: SawitQColors.forest),
        const SizedBox(height: 12),
        Text(
          title,
          style: const TextStyle(fontSize: 11, color: SawitQColors.mutedText),
        ),
        const SizedBox(height: 2),
        Text(
          'Rp ${formatThousands(amount)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}

class _LoanCard extends StatelessWidget {
  const _LoanCard({required this.loan, this.onEdit, this.onDelete});
  final FinanceLoan loan;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    margin: const EdgeInsets.only(bottom: 8),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: SawitQColors.border),
    ),
    child: ListTile(
      leading: const CircleAvatar(
        backgroundColor: SawitQColors.orangeSoft,
        child: Icon(
          Icons.account_balance_outlined,
          color: SawitQColors.orangeDark,
        ),
      ),
      title: Text(
        loan.memberName,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        loan.purpose.isEmpty
            ? 'Pokok Rp ${formatThousands(loan.principalAmount)}'
            : loan.purpose,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text(
                'Sisa',
                style: TextStyle(fontSize: 10, color: SawitQColors.mutedText),
              ),
              Text(
                'Rp ${formatThousands(loan.outstandingAmount)}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          if (onEdit != null && onDelete != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Edit pinjaman',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 34,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: onEdit,
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: SawitQColors.forest,
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus pinjaman',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 34,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: SawitQColors.orangeDark,
                  ),
                ),
              ],
            ),
        ],
      ),
    ),
  );
}

class _SavingsCard extends StatelessWidget {
  const _SavingsCard(this.transaction, {this.onEdit, this.onDelete});
  final FinanceSavingsTransaction transaction;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    margin: const EdgeInsets.only(bottom: 8),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: SawitQColors.border),
    ),
    child: ListTile(
      leading: CircleAvatar(
        backgroundColor: transaction.isDeposit
            ? SawitQColors.paleGreen
            : SawitQColors.orangeSoft,
        child: Icon(
          transaction.isDeposit ? Icons.south_west : Icons.north_east,
          color: transaction.isDeposit
              ? SawitQColors.forest
              : SawitQColors.orangeDark,
        ),
      ),
      title: Text(
        transaction.memberName,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        transaction.description.isEmpty
            ? transaction.source == 'payroll'
                  ? 'Dari nota gajian · ubah lewat nota'
                  : transaction.isDeposit
                  ? 'Setoran simpanan'
                  : 'Penarikan simpanan'
            : transaction.description,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${transaction.isDeposit ? '+' : '-'}Rp ${formatThousands(transaction.amount)}',
            style: TextStyle(
              color: transaction.isDeposit
                  ? SawitQColors.forest
                  : SawitQColors.orangeDark,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (onEdit != null && onDelete != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Edit simpanan',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 34,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: onEdit,
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: SawitQColors.forest,
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus simpanan',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 34,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: SawitQColors.orangeDark,
                  ),
                ),
              ],
            ),
        ],
      ),
    ),
  );
}

class _RepaymentCard extends StatelessWidget {
  const _RepaymentCard({required this.item, this.onEdit, this.onDelete});
  final FinanceLoanTransaction item;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    margin: const EdgeInsets.only(bottom: 8),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: SawitQColors.border),
    ),
    child: ListTile(
      leading: const CircleAvatar(
        backgroundColor: SawitQColors.paleGreen,
        child: Icon(Icons.payments_outlined, color: SawitQColors.forest),
      ),
      title: Text(
        item.memberName,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        item.description.isEmpty
            ? (item.payrollReceiptId == null
                  ? 'Pembayaran pinjaman'
                  : 'Angsuran nota · ubah lewat nota gajian')
            : item.description,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '−Rp ${formatThousands(item.amount)}',
            style: const TextStyle(
              color: SawitQColors.orangeDark,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (onEdit != null && onDelete != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Edit angsuran',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 34,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: onEdit,
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: SawitQColors.forest,
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus angsuran',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 34,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: SawitQColors.orangeDark,
                  ),
                ),
              ],
            ),
        ],
      ),
    ),
  );
}

class _SavingsDraft {
  const _SavingsDraft(this.memberId, this.type, this.amount, this.description);
  final String memberId;
  final String type;
  final double amount;
  final String description;
}

class _SavingsDialog extends StatefulWidget {
  const _SavingsDialog({required this.members, this.initial});
  final List<OrganizationMember> members;
  final FinanceSavingsTransaction? initial;

  @override
  State<_SavingsDialog> createState() => _SavingsDialogState();
}

class _SavingsDialogState extends State<_SavingsDialog> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _description;
  String? _memberId;
  late String _type;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _amount = TextEditingController(
      text: initial == null ? '' : formatThousands(initial.amount),
    );
    _description = TextEditingController(text: initial?.description ?? '');
    _memberId = initial?.memberId;
    _type = initial?.type ?? 'deposit';
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_key.currentState!.validate() || _memberId == null) return;
    final amount = parseGroupedNumber(_amount.text);
    if (amount == null) return;
    Navigator.pop(
      context,
      _SavingsDraft(_memberId!, _type, amount, _description.text),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initial == null ? 'Catat simpanan' : 'Edit simpanan'),
    content: Form(
      key: _key,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _memberId,
              decoration: const InputDecoration(labelText: 'Anggota'),
              items: [
                for (final member in widget.members)
                  DropdownMenuItem(value: member.id, child: Text(member.name)),
              ],
              onChanged: widget.initial == null
                  ? (value) => setState(() => _memberId = value)
                  : null,
              validator: (value) => value == null ? 'Pilih anggota' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Jenis transaksi'),
              items: const [
                DropdownMenuItem(value: 'deposit', child: Text('Setoran')),
                DropdownMenuItem(value: 'withdrawal', child: Text('Penarikan')),
              ],
              onChanged: (value) => setState(() => _type = value ?? 'deposit'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: const [
                ThousandsInputFormatter(allowDecimal: true),
              ],
              decoration: const InputDecoration(
                labelText: 'Nominal',
                prefixText: 'Rp ',
              ),
              validator: (value) {
                final amount = parseGroupedNumber(value ?? '');
                return amount == null || amount <= 0
                    ? 'Nominal harus lebih dari nol'
                    : null;
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              decoration: const InputDecoration(
                labelText: 'Keterangan (opsional)',
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton.icon(
        onPressed: _submit,
        icon: const Icon(Icons.save_outlined),
        label: Text(widget.initial == null ? 'Simpan' : 'Simpan perubahan'),
      ),
    ],
  );
}

class _LoanDraft {
  const _LoanDraft(this.memberId, this.amount, this.purpose);
  final String memberId;
  final double amount;
  final String purpose;
}

class _NewLoanDialog extends StatefulWidget {
  const _NewLoanDialog({required this.members});
  final List<OrganizationMember> members;

  @override
  State<_NewLoanDialog> createState() => _NewLoanDialogState();
}

class _NewLoanDialogState extends State<_NewLoanDialog> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _purpose;
  String? _memberId;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController();
    _purpose = TextEditingController();
  }

  @override
  void dispose() {
    _amount.dispose();
    _purpose.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_key.currentState!.validate() || _memberId == null) return;
    final amount = parseGroupedNumber(_amount.text);
    if (amount == null) return;
    Navigator.pop(context, _LoanDraft(_memberId!, amount, _purpose.text));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Catat pinjaman baru'),
    content: Form(
      key: _key,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _memberId,
              decoration: const InputDecoration(labelText: 'Anggota'),
              items: [
                for (final member in widget.members)
                  DropdownMenuItem(value: member.id, child: Text(member.name)),
              ],
              onChanged: (value) => setState(() => _memberId = value),
              validator: (value) => value == null ? 'Pilih anggota' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: const [
                ThousandsInputFormatter(allowDecimal: true),
              ],
              decoration: const InputDecoration(
                labelText: 'Jumlah pinjaman',
                prefixText: 'Rp ',
              ),
              validator: (value) {
                final amount = parseGroupedNumber(value ?? '');
                return amount == null || amount <= 0
                    ? 'Nominal harus lebih dari nol'
                    : null;
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _purpose,
              decoration: const InputDecoration(
                labelText: 'Tujuan pinjaman (opsional)',
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Simpan pinjaman')),
    ],
  );
}

class _RepaymentDraft {
  const _RepaymentDraft(this.loanId, this.amount, this.description);
  final String loanId;
  final double amount;
  final String description;
}

class _RepaymentDialog extends StatefulWidget {
  const _RepaymentDialog({required this.loans, this.initial});
  final List<FinanceLoan> loans;
  final FinanceLoanTransaction? initial;

  @override
  State<_RepaymentDialog> createState() => _RepaymentDialogState();
}

class _RepaymentDialogState extends State<_RepaymentDialog> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _description;
  String? _loanId;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(
      text: widget.initial == null
          ? ''
          : formatThousands(widget.initial!.amount),
    );
    _description = TextEditingController(
      text: widget.initial?.description ?? 'Pembayaran pinjaman',
    );
    _loanId = widget.initial?.loanId;
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  FinanceLoan? get _selectedLoan =>
      widget.loans.where((loan) => loan.id == _loanId).firstOrNull;

  void _submit() {
    if (!_key.currentState!.validate() || _loanId == null) return;
    final amount = parseGroupedNumber(_amount.text);
    if (amount == null) return;
    Navigator.pop(
      context,
      _RepaymentDraft(_loanId!, amount, _description.text),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Bayar pinjaman'),
    content: Form(
      key: _key,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _loanId,
              decoration: const InputDecoration(labelText: 'Pilih pinjaman'),
              items: [
                for (final loan in widget.loans)
                  DropdownMenuItem(
                    value: loan.id,
                    child: Text(
                      '${loan.memberName} · sisa Rp ${formatThousands(loan.outstandingAmount)}',
                    ),
                  ),
              ],
              onChanged: widget.initial == null
                  ? (value) => setState(() => _loanId = value)
                  : null,
              validator: (value) => value == null ? 'Pilih pinjaman' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: const [
                ThousandsInputFormatter(allowDecimal: true),
              ],
              decoration: const InputDecoration(
                labelText: 'Nominal pembayaran',
                prefixText: 'Rp ',
              ),
              validator: (value) {
                final amount = parseGroupedNumber(value ?? '');
                final loan = _selectedLoan;
                if (amount == null || amount <= 0) {
                  return 'Nominal harus lebih dari nol';
                }
                if (loan != null &&
                    amount >
                        loan.outstandingAmount +
                            (widget.initial?.amount ?? 0)) {
                  return 'Melebihi sisa pinjaman';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              decoration: const InputDecoration(labelText: 'Keterangan'),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: _submit,
        child: Text(
          widget.initial == null ? 'Simpan pembayaran' : 'Simpan perubahan',
        ),
      ),
    ],
  );
}

class _InfoPanel extends StatelessWidget {
  const _InfoPanel({required this.message, this.action});
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: SawitQColors.border),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Text(message), if (action != null) action!],
    ),
  );
}

class _EditLoanDialog extends StatefulWidget {
  const _EditLoanDialog({required this.loan, required this.hasRepayments});
  final FinanceLoan loan;
  final bool hasRepayments;

  @override
  State<_EditLoanDialog> createState() => _EditLoanDialogState();
}

class _EditLoanDialogState extends State<_EditLoanDialog> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _purpose;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(
      text: formatThousands(widget.loan.principalAmount),
    );
    _purpose = TextEditingController(text: widget.loan.purpose);
  }

  @override
  void dispose() {
    _amount.dispose();
    _purpose.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_key.currentState!.validate()) return;
    Navigator.pop(
      context,
      _LoanDraft(
        widget.loan.memberId,
        parseGroupedNumber(_amount.text)!,
        _purpose.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit pinjaman'),
    content: Form(
      key: _key,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _amount,
            enabled: !widget.hasRepayments,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: const [
              ThousandsInputFormatter(allowDecimal: true),
            ],
            decoration: const InputDecoration(
              labelText: 'Pokok pinjaman',
              prefixText: 'Rp ',
            ),
            validator: (value) {
              final amount = parseGroupedNumber(value ?? '');
              return amount == null || amount <= 0
                  ? 'Nominal harus lebih dari nol'
                  : null;
            },
          ),
          if (widget.hasRepayments) ...[
            const SizedBox(height: 8),
            const Text(
              'Pokok terkunci karena pinjaman sudah memiliki riwayat angsuran. Keterangan masih dapat diubah.',
              style: TextStyle(color: SawitQColors.mutedText, fontSize: 12),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _purpose,
            decoration: const InputDecoration(labelText: 'Tujuan pinjaman'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton.icon(
        onPressed: _submit,
        icon: const Icon(Icons.save_outlined),
        label: const Text('Simpan'),
      ),
    ],
  );
}
