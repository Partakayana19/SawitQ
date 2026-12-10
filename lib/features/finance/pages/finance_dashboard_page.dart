import 'package:flutter/material.dart';

import '../../auth/models/user_profile.dart';
import '../../../theme/sawitq_theme.dart';
import 'finance_deductions_page.dart';
import 'finance_overview_page.dart';
import 'finance_payroll_page.dart';
import 'finance_savings_loans_page.dart';

class FinanceDashboardPage extends StatelessWidget {
  const FinanceDashboardPage({required this.profile, super.key});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 4,
    child: Scaffold(
      backgroundColor: SawitQColors.canvas,
      appBar: AppBar(
        title: const Text('Keuangan'),
        bottom: const TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(icon: Icon(Icons.space_dashboard_outlined), text: 'Ringkasan'),
            Tab(icon: Icon(Icons.receipt_long_outlined), text: 'Gajian'),
            Tab(icon: Icon(Icons.savings_outlined), text: 'Simpan Pinjam'),
            Tab(icon: Icon(Icons.remove_circle_outline), text: 'Potongan'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          FinanceOverviewPage(profile: profile),
          FinancePayrollPage(profile: profile),
          FinanceSavingsLoansPage(profile: profile),
          FinanceDeductionsPage(profile: profile),
        ],
      ),
    ),
  );
}
