import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../../auth/models/user_profile.dart';
import '../../organization_members/data/organization_member_repository.dart';
import '../../organization_members/models/organization_member.dart';
import '../../shared/utils/number_format.dart';
import '../data/finance_repository.dart';
import '../models/finance_records.dart';

class FinanceDeductionsPage extends StatefulWidget {
  const FinanceDeductionsPage({required this.profile, super.key});

  final UserProfile profile;

  @override
  State<FinanceDeductionsPage> createState() => _FinanceDeductionsPageState();
}

class _FinanceDeductionsPageState extends State<FinanceDeductionsPage> {
  late final FinanceRepository _financeRepository;
  late final OrganizationMemberRepository _memberRepository;
  List<FinanceDeduction> _deductions = const [];
  List<OrganizationMember> _members = const [];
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
        _financeRepository.fetchDeductions(widget.profile.id),
        _memberRepository.fetchForOrganization(widget.profile.id),
      ]);
      if (!mounted) return;
      setState(() {
        _deductions = results[0] as List<FinanceDeduction>;
        _members = results[1] as List<OrganizationMember>;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Data potongan belum dapat dimuat. Pastikan migration Keuangan sudah diterapkan.';
      });
      debugPrint('Load finance deductions failed: $error');
    }
  }

  Future<void> _addDeduction() async {
    if (_members.isEmpty) {
      _message('Tambahkan anggota terlebih dahulu.', isError: true);
      return;
    }
    final draft = await showDialog<_DeductionDraft>(
      context: context,
      builder: (_) => const _DeductionDialog(),
    );
    if (draft == null || !mounted) return;
    setState(() => _saving = true);
    try {
      final count = await _financeRepository.addCommonDeduction(
        title: draft.title,
        rate: draft.rate,
        basis: draft.basis,
        periodStart: draft.periodStart,
        periodEnd: draft.periodEnd,
      );
      await _load();
      if (mounted) {
        _message(
          count == 0
              ? 'Belum ada anggota dengan kebun atau hasil panen pada periode tersebut.'
              : 'Potongan berhasil dibuat untuk $count anggota.',
        );
      }
    } catch (error) {
      if (mounted) _message(_errorText(error), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editDeduction(FinanceDeduction deduction) async {
    final draft = await showDialog<_ManualDeductionDraft>(
      context: context,
      builder: (_) => _ManualDeductionDialog(deduction: deduction),
    );
    if (draft == null || !mounted) return;
    await _runDeductionAction(
      () => _financeRepository.updateDeduction(
        id: deduction.id,
        title: draft.title,
        amount: draft.amount,
      ),
      'Potongan berhasil diperbarui.',
    );
  }

  Future<void> _deleteDeduction(FinanceDeduction deduction) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus potongan?'),
        content: Text(
          deduction.isPending
              ? '${deduction.title} · ${deduction.memberName} akan dihapus.'
              : '${deduction.title} akan dihapus dari nota gajian ${deduction.memberName}. Total potongan dan gaji bersih nota akan dihitung ulang.',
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
            label: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runDeductionAction(
      () => _financeRepository.deleteDeduction(deduction.id),
      'Potongan berhasil dihapus.',
    );
  }

  Future<void> _runDeductionAction(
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
  Widget build(BuildContext context) {
    final pending = _deductions.where((item) => item.isPending).toList();
    final applied = _deductions.where((item) => !item.isPending).toList();
    final pendingAmount = pending.fold<double>(
      0,
      (total, item) => total + item.amount,
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving ? null : _addDeduction,
        icon: const Icon(Icons.add),
        label: const Text('Tambah potongan bersama'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 92),
          children: [
            const Text(
              'Potongan anggota',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 5),
            const Text(
              'Atur potongan bersama berdasarkan jumlah kebun, kilogram TBS, atau nominal per anggota. Potongan masuk ke nota gajian.',
              style: TextStyle(color: SawitQColors.mutedText, fontSize: 13),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [SawitQColors.forest, SawitQColors.leaf],
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const Icon(Icons.remove_circle_outline, color: Colors.white),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Belum masuk nota gajian',
                          style: TextStyle(color: Color(0xFFDCE9DF)),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Rp ${formatThousands(pendingAmount)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${pending.length} item',
                    style: const TextStyle(color: Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _PageMessage(
                text: _error!,
                action: TextButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
              )
            else if (_deductions.isEmpty)
              const _PageMessage(
                text: 'Belum ada potongan. Tambahkan potongan untuk anggota.',
              )
            else ...[
              const Text(
                'Menunggu gajian',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (pending.isEmpty)
                const _PageMessage(
                  text: 'Semua potongan sudah dicatat pada nota gajian.',
                )
              else
                ...pending.map(
                  (item) => _DeductionCard(
                    item: item,
                    onEdit: () => _editDeduction(item),
                    onDelete: () => _deleteDeduction(item),
                  ),
                ),
              if (applied.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text(
                  'Riwayat terpakai',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                ...applied.map(
                  (item) => _DeductionCard(
                    item: item,
                    onEdit: () => _editDeduction(item),
                    onDelete: () => _deleteDeduction(item),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  String _errorText(Object error) => error is PostgrestException
      ? error.message
      : 'Potongan belum dapat disimpan: $error';
}

class _DeductionCard extends StatelessWidget {
  const _DeductionCard({required this.item, this.onEdit, this.onDelete});

  final FinanceDeduction item;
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
        backgroundColor: item.isPending
            ? SawitQColors.orangeSoft
            : SawitQColors.paleGreen,
        child: Icon(
          item.isPending ? Icons.pending_actions : Icons.check_circle_outline,
          color: item.isPending ? SawitQColors.orangeDark : SawitQColors.forest,
        ),
      ),
      title: Text(
        item.title,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${item.memberName} · ${item.isPending ? 'Menunggu' : 'Sudah masuk nota'}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Rp ${formatThousands(item.amount)}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          if (onEdit != null && onDelete != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Edit potongan',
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
                  tooltip: 'Hapus potongan',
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

class _DeductionDraft {
  const _DeductionDraft({
    required this.title,
    required this.rate,
    required this.basis,
    this.periodStart,
    this.periodEnd,
  });

  final String title;
  final double rate;
  final String basis;
  final DateTime? periodStart;
  final DateTime? periodEnd;
}

class _DeductionDialog extends StatefulWidget {
  const _DeductionDialog();

  @override
  State<_DeductionDialog> createState() => _DeductionDialogState();
}

class _DeductionDialogState extends State<_DeductionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController(text: 'Iuran kebun');
  final _rateController = TextEditingController(text: '20.000');
  String _basis = 'per_farm';
  DateTime _periodStart = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );
  DateTime _periodEnd = DateTime.now();

  @override
  void dispose() {
    _titleController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool start}) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: start ? _periodStart : _periodEnd,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (start) {
        _periodStart = selected;
        if (_periodEnd.isBefore(selected)) _periodEnd = selected;
      } else {
        _periodEnd = selected;
      }
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _DeductionDraft(
        title: _titleController.text.trim(),
        rate: parseGroupedNumber(_rateController.text)!,
        basis: _basis,
        periodStart: _basis == 'per_kg' ? _periodStart : null,
        periodEnd: _basis == 'per_kg' ? _periodEnd : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Potongan bersama'),
    content: Form(
      key: _formKey,
      child: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _basis,
                decoration: const InputDecoration(
                  labelText: 'Jenis perhitungan',
                  prefixIcon: Icon(Icons.calculate_outlined),
                ),
                items: const [
                  DropdownMenuItem(value: 'per_farm', child: Text('Per kebun')),
                  DropdownMenuItem(
                    value: 'per_kg',
                    child: Text('Operasional per kg TBS'),
                  ),
                  DropdownMenuItem(
                    value: 'per_member',
                    child: Text('Lainnya — nominal per anggota'),
                  ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _basis = value;
                    if (value == 'per_farm') {
                      _titleController.text = 'Iuran kebun';
                      _rateController.text = '20.000';
                    } else if (value == 'per_kg') {
                      _titleController.text = 'Operasional TBS';
                      _rateController.text = '300';
                    } else {
                      _titleController.text = 'Potongan lainnya';
                      _rateController.text = '20.000';
                    }
                  });
                },
              ),
              const SizedBox(height: 8),
              Text(
                switch (_basis) {
                  'per_farm' =>
                    'Tarif dikalikan jumlah kebun yang terhubung ke setiap anggota.',
                  'per_kg' =>
                    'Tarif dikalikan total kg panen TBS anggota pada periode.',
                  _ => 'Nominal yang sama dipotong untuk setiap anggota.',
                },
                style: const TextStyle(
                  color: SawitQColors.mutedText,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Nama potongan',
                  hintText: 'Contoh: kas kelompok',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Nama potongan wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _rateController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [
                  ThousandsInputFormatter(allowDecimal: true),
                ],
                decoration: InputDecoration(
                  labelText: switch (_basis) {
                    'per_farm' => 'Tarif per kebun',
                    'per_kg' => 'Tarif per kg',
                    _ => 'Nominal per anggota',
                  },
                  prefixText: 'Rp ',
                ),
                validator: (value) {
                  final amount = parseGroupedNumber(value ?? '');
                  return amount == null || amount <= 0
                      ? 'Tarif harus lebih dari nol'
                      : null;
                },
              ),
              if (_basis == 'per_kg') ...[
                const SizedBox(height: 14),
                const Text(
                  'Periode panen yang dihitung',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _pickDate(start: true),
                        child: Text(_dateLabel(_periodStart)),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Text('s/d'),
                    ),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _pickDate(start: false),
                        child: Text(_dateLabel(_periodEnd)),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Simpan')),
    ],
  );

  String _dateLabel(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class _PageMessage extends StatelessWidget {
  const _PageMessage({required this.text, this.action});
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

class _ManualDeductionDraft {
  const _ManualDeductionDraft(this.title, this.amount);
  final String title;
  final double amount;
}

class _ManualDeductionDialog extends StatefulWidget {
  const _ManualDeductionDialog({required this.deduction});
  final FinanceDeduction deduction;

  @override
  State<_ManualDeductionDialog> createState() => _ManualDeductionDialogState();
}

class _ManualDeductionDialogState extends State<_ManualDeductionDialog> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _amount;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.deduction.title);
    _amount = TextEditingController(
      text: formatThousands(widget.deduction.amount),
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_key.currentState!.validate()) return;
    Navigator.pop(
      context,
      _ManualDeductionDraft(
        _title.text.trim(),
        parseGroupedNumber(_amount.text)!,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit potongan'),
    content: Form(
      key: _key,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!widget.deduction.isPending) ...[
            const Text(
              'Perubahan ini langsung memperbarui total potongan dan gaji bersih pada nota.',
              style: TextStyle(color: SawitQColors.mutedText, fontSize: 12),
            ),
            const SizedBox(height: 12),
          ],
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Nama potongan'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Nama wajib diisi'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
