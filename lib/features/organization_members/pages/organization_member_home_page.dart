import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../../finance/data/finance_repository.dart';
import '../../finance/models/finance_records.dart';
import '../../shared/utils/number_format.dart';
import '../data/organization_member_repository.dart';
import '../models/organization_member.dart';
import '../../auth/models/user_profile.dart';

class OrganizationMemberHomePage extends StatefulWidget {
  const OrganizationMemberHomePage({
    required this.profile,
    required this.onSignOut,
    super.key,
  });

  final UserProfile profile;
  final VoidCallback onSignOut;

  @override
  State<OrganizationMemberHomePage> createState() =>
      _OrganizationMemberHomePageState();
}

class _OrganizationMemberHomePageState
    extends State<OrganizationMemberHomePage> {
  late final OrganizationMemberRepository _memberRepository;
  late final FinanceRepository _financeRepository;
  OrganizationMember? _member;
  List<PayrollReceipt> _receipts = const [];
  List<FinanceLoan> _loans = const [];
  List<FinanceSavingsTransaction> _savings = const [];
  bool _loading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final client = Supabase.instance.client;
    _memberRepository = OrganizationMemberRepository(client);
    _financeRepository = FinanceRepository(client);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final member = await _memberRepository.fetchForSignedInUser(
        widget.profile.id,
      );
      final results = await Future.wait([
        _financeRepository.fetchPayrollForMember(member.id),
        _financeRepository.fetchLoansForMember(member.id),
        _financeRepository.fetchSavingsForMember(member.id),
      ]);
      if (!mounted) return;
      setState(() {
        _member = member;
        _receipts = results[0] as List<PayrollReceipt>;
        _loans = results[1] as List<FinanceLoan>;
        _savings = results[2] as List<FinanceSavingsTransaction>;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage =
            'Data anggota belum terhubung. Hubungi pengurus kelompok untuk bantuan.';
      });
      debugPrint('Load linked member portal failed: $error');
    }
  }

  double get _savingsBalance => _savings.fold<double>(
    0,
    (total, item) => total + (item.isDeposit ? item.amount : -item.amount),
  );

  double get _loanBalance => _loans
      .where((loan) => loan.isActive)
      .fold<double>(0, (total, loan) => total + loan.outstandingAmount);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: SawitQColors.canvas,
    appBar: AppBar(
      title: const Text('Ruang Anggota'),
      actions: [
        IconButton(
          tooltip: 'Keluar',
          onPressed: widget.onSignOut,
          icon: const Icon(Icons.logout_rounded),
        ),
      ],
    ),
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Text(
              'Halo, ${_member?.name ?? widget.profile.fullName}',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 5),
            Text(
              widget.profile.organizationName.isEmpty
                  ? 'Informasi keanggotaan kelompok'
                  : widget.profile.organizationName,
              style: const TextStyle(
                color: SawitQColors.mutedText,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_errorMessage != null)
              _MemberMessage(
                text: _errorMessage!,
                action: TextButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
              )
            else ...[
              _MemberIdentityCard(member: _member!),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MemberMetric(
                      label: 'Saldo simpanan',
                      value: _money(_savingsBalance),
                      icon: Icons.savings_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MemberMetric(
                      label: 'Sisa pinjaman',
                      value: _money(_loanBalance),
                      icon: Icons.account_balance_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Nota gajian',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text('${_receipts.length} nota'),
                ],
              ),
              const SizedBox(height: 8),
              if (_receipts.isEmpty)
                const _MemberMessage(text: 'Belum ada nota gajian tercatat.')
              else
                ..._receipts.map(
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
                        '${_date(receipt.periodStart)} - ${_date(receipt.periodEnd)}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'Kotor ${_money(receipt.grossSalary)} · Potongan ${_money(receipt.deductionTotal + receipt.savingsContribution + receipt.loanRepayment)}',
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
              const SizedBox(height: 16),
              const Text(
                'Riwayat simpanan',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (_savings.isEmpty)
                const _MemberMessage(text: 'Belum ada transaksi simpanan.')
              else
                ..._savings
                    .take(20)
                    .map(
                      (item) => ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                        ),
                        leading: Icon(
                          item.isDeposit ? Icons.south_west : Icons.north_east,
                          color: item.isDeposit
                              ? SawitQColors.forest
                              : SawitQColors.orangeDark,
                        ),
                        title: Text(
                          item.description.isEmpty
                              ? item.isDeposit
                                    ? 'Setoran simpanan'
                                    : 'Penarikan simpanan'
                              : item.description,
                        ),
                        subtitle: Text(_date(item.createdAt)),
                        trailing: Text(
                          '${item.isDeposit ? '+' : '-'}${_money(item.amount)}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _MemberIdentityCard extends StatelessWidget {
  const _MemberIdentityCard({required this.member});
  final OrganizationMember member;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [SawitQColors.forest, SawitQColors.leaf],
      ),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      children: [
        const CircleAvatar(
          backgroundColor: SawitQColors.orange,
          child: Icon(Icons.person_outline, color: Colors.white),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                member.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'No. kebun ${member.farmNumber}',
                style: const TextStyle(color: Color(0xFFDCE9DF)),
              ),
              if (member.email != null)
                Text(
                  member.email!,
                  style: const TextStyle(color: Color(0xFFDCE9DF)),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _MemberMetric extends StatelessWidget {
  const _MemberMetric({
    required this.label,
    required this.value,
    required this.icon,
  });
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 112),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: SawitQColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Icon(icon, color: SawitQColors.forest),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: SawitQColors.mutedText),
        ),
      ],
    ),
  );
}

class _MemberMessage extends StatelessWidget {
  const _MemberMessage({required this.text, this.action});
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
