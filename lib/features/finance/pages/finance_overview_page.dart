import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../../auth/models/user_profile.dart';
import '../../shared/utils/number_format.dart';
import '../data/finance_repository.dart';
import '../models/finance_records.dart';

class FinanceOverviewPage extends StatefulWidget {
  const FinanceOverviewPage({required this.profile, super.key});

  final UserProfile profile;

  @override
  State<FinanceOverviewPage> createState() => _FinanceOverviewPageState();
}

class _FinanceOverviewPageState extends State<FinanceOverviewPage> {
  late final FinanceRepository _repository;
  List<PayrollReceipt> _receipts = const [];
  List<FinanceDeduction> _deductions = const [];
  List<FinanceLoan> _loans = const [];
  List<FinanceSavingsTransaction> _savings = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = FinanceRepository(Supabase.instance.client);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _repository.fetchPayrollReceipts(widget.profile.id),
        _repository.fetchDeductions(widget.profile.id),
        _repository.fetchLoans(widget.profile.id),
        _repository.fetchSavingsTransactions(widget.profile.id),
      ]);
      if (!mounted) return;
      setState(() {
        _receipts = results[0] as List<PayrollReceipt>;
        _deductions = results[1] as List<FinanceDeduction>;
        _loans = results[2] as List<FinanceLoan>;
        _savings = results[3] as List<FinanceSavingsTransaction>;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Data keuangan belum dapat dimuat. Pastikan migration Keuangan sudah diterapkan.';
      });
      debugPrint('Load finance overview failed: $error');
    }
  }

  double get _savingsBalance => _savings.fold<double>(
    0,
    (total, transaction) =>
        total +
        (transaction.isDeposit ? transaction.amount : -transaction.amount),
  );

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Text(
          'Keuangan ${widget.profile.organizationName.isEmpty ? 'kelompok' : widget.profile.organizationName}',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 5),
        const Text(
          'Rekap gajian bersih, potongan, simpanan, dan pinjaman anggota.',
          style: TextStyle(color: SawitQColors.mutedText, fontSize: 13),
        ),
        const SizedBox(height: 18),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(30),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          _InfoCard(
            message: _error!,
            action: TextButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
            ),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: 'Gaji bersih tercatat',
                  value: _money(
                    _receipts.fold<double>(
                      0,
                      (total, receipt) => total + receipt.netSalary,
                    ),
                  ),
                  icon: Icons.payments_outlined,
                  color: SawitQColors.forest,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricCard(
                  label: 'Potongan menunggu',
                  value: _money(
                    _deductions
                        .where((deduction) => deduction.isPending)
                        .fold<double>(
                          0,
                          (total, deduction) => total + deduction.amount,
                        ),
                  ),
                  icon: Icons.remove_circle_outline,
                  color: SawitQColors.orangeDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: 'Saldo simpanan',
                  value: _money(_savingsBalance),
                  icon: Icons.savings_outlined,
                  color: SawitQColors.forest,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricCard(
                  label: 'Sisa pinjaman',
                  value: _money(
                    _loans
                        .where((loan) => loan.isActive)
                        .fold<double>(
                          0,
                          (total, loan) => total + loan.outstandingAmount,
                        ),
                  ),
                  icon: Icons.account_balance_outlined,
                  color: SawitQColors.orangeDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Nota gajian terbaru',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              Text('${_receipts.length} nota'),
            ],
          ),
          const SizedBox(height: 8),
          if (_receipts.isEmpty)
            const _InfoCard(
              message: 'Belum ada nota. Buat nota gajian dari tab Gajian.',
            )
          else
            ..._receipts
                .take(5)
                .map(
                  (receipt) => Card(
                    color: Colors.white,
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(color: SawitQColors.border),
                    ),
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: SawitQColors.paleGreen,
                        child: Icon(
                          Icons.receipt_long_outlined,
                          color: SawitQColors.forest,
                        ),
                      ),
                      title: Text(
                        receipt.memberName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${_date(receipt.periodStart)} - ${_date(receipt.periodEnd)}',
                      ),
                      trailing: Text(
                        _money(receipt.netSalary),
                        style: const TextStyle(
                          color: SawitQColors.forest,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
        ],
      ],
    ),
  );
}

String _money(num amount) => 'Rp ${formatThousands(amount, decimals: 0)}';

String _date(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    height: 128,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: SawitQColors.border),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Icon(icon, color: color, size: 20),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: SawitQColors.mutedText),
        ),
      ],
    ),
  );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.message, this.action});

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
