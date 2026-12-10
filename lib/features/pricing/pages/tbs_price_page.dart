import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/models/user_profile.dart';
import '../../chat/pages/tbs_chat_inbox_page.dart';
import '../../chat/pages/tbs_chat_thread_page.dart';
import '../../shared/utils/number_format.dart';
import '../../shared/utils/supabase_error_message.dart';
import '../../../theme/sawitq_theme.dart';
import '../data/tbs_price_repository.dart';
import '../models/tbs_price.dart';

class TbsPricePage extends StatefulWidget {
  const TbsPricePage({required this.profile, super.key});

  final UserProfile profile;

  @override
  State<TbsPricePage> createState() => _TbsPricePageState();
}

class _TbsPricePageState extends State<TbsPricePage> {
  late final TbsPriceRepository _repository;
  List<TbsPrice> _prices = const [];
  TbsPriceSource? _filter;
  bool _loading = true;
  bool _saving = false;

  String get _role => widget.profile.role.databaseValue;
  bool get _isFarmer =>
      const {'petani_mandiri', 'kelompok', 'kud'}.contains(_role);
  bool get _canChat => _isFarmer || _role == 'pabrik' || _role == 'lapak';
  TbsPriceSource? get _managedSource => switch (_role) {
    'pabrik' => TbsPriceSource.pabrik,
    'lapak' => TbsPriceSource.lapak,
    'owner' => TbsPriceSource.disbun,
    _ => null,
  };

  @override
  void initState() {
    super.initState();
    _repository = TbsPriceRepository(Supabase.instance.client);
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final prices = await _repository.fetchLatest();
      if (!mounted) return;
      setState(() {
        _prices = prices;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message(userFacingSupabaseError(error), error: true);
    }
  }

  List<TbsPrice> get _visiblePrices {
    final filtered = _filter == null
        ? _prices.toList()
        : _prices.where((price) => price.source == _filter).toList();
    final sourceOrder = {
      TbsPriceSource.pabrik: 0,
      TbsPriceSource.lapak: 1,
      TbsPriceSource.disbun: 2,
    };
    filtered.sort((a, b) {
      final sourceComparison = sourceOrder[a.source]!.compareTo(
        sourceOrder[b.source]!,
      );
      if (_filter == null && sourceComparison != 0) return sourceComparison;
      final dateComparison = b.effectiveDate.compareTo(a.effectiveDate);
      return dateComparison != 0
          ? dateComparison
          : b.createdAt.compareTo(a.createdAt);
    });
    return filtered;
  }

  bool _canManage(TbsPrice price) =>
      _managedSource == price.source && price.publisherId == widget.profile.id;

  Future<void> _openInbox() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => TbsChatInboxPage(profile: widget.profile),
      ),
    );
  }

  Future<void> _askVendor(TbsPrice price) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => TbsChatThreadPage(
          profile: widget.profile,
          vendorId: price.publisherId,
          initialMessage:
              'Halo, saya ingin bertanya mengenai harga TBS ${price.source.label} '
              'di ${price.region}. Apakah harga Rp ${formatThousands(price.pricePerKg)} '
              '/kg masih berlaku dan bagaimana syarat penjualannya?',
        ),
      ),
    );
  }

  void _message(String text, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: error ? const Color(0xFF9B2C2C) : null,
        ),
      );
  }

  Future<void> _edit([TbsPrice? price]) async {
    final source = _managedSource;
    if (source == null) return;
    final draft = await showDialog<_PriceDraft>(
      context: context,
      builder: (_) => _PriceEditorDialog(source: source, price: price),
    );
    if (draft == null || !mounted) return;
    setState(() => _saving = true);
    try {
      await _repository.save(
        id: price?.id,
        source: source,
        pricePerKg: draft.price,
        region: draft.region,
        effectiveDate: draft.date,
        note: draft.note,
      );
      _message(
        price == null
            ? 'Harga TBS berhasil dipublikasikan.'
            : 'Harga diperbarui.',
      );
      await _load();
    } catch (error) {
      _message(userFacingSupabaseError(error), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete(TbsPrice price) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus harga?'),
        content: const Text('Data harga ini akan dihapus dari daftar.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _repository.delete(price.id);
      _message('Harga berhasil dihapus.');
      await _load();
    } catch (error) {
      _message(userFacingSupabaseError(error), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Harga TBS Terbaru'),
      actions: [
        if (_canChat)
          IconButton(
            tooltip: 'Pesan harga TBS',
            onPressed: _openInbox,
            icon: const Icon(Icons.chat_bubble_outline_rounded),
          ),
        if (_managedSource != null)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton.filled(
              tooltip: 'Publikasikan harga',
              onPressed: _saving ? null : () => _edit(),
              icon: const Icon(Icons.add_rounded),
            ),
          ),
      ],
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: const LinearGradient(
                      colors: [SawitQColors.forest, SawitQColors.leaf],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: const Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Informasi harga TBS',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Bandingkan harga dari Pabrik, Lapak, dan DISBUN.',
                              style: TextStyle(color: Color(0xFFDCEADF)),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 12),
                      Icon(
                        Icons.price_change_rounded,
                        color: Color(0xFFFFCB91),
                        size: 40,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  children: [
                    _PriceFilterChip(
                      label: 'Semua',
                      selected: _filter == null,
                      onTap: () => setState(() => _filter = null),
                    ),
                    for (final source in TbsPriceSource.values)
                      _PriceFilterChip(
                        label: source.label,
                        selected: _filter == source,
                        onTap: () => setState(() => _filter = source),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_visiblePrices.isEmpty)
                  _EmptyPriceState(
                    canPost: _managedSource != null,
                    onPost: () => _edit(),
                  )
                else
                  ..._visiblePrices.map(
                    (price) => Padding(
                      padding: const EdgeInsets.only(bottom: 11),
                      child: _PriceCard(
                        price: price,
                        manageable: _canManage(price),
                        onEdit: () => _edit(price),
                        onDelete: () => _delete(price),
                        canContact:
                            _isFarmer && price.source != TbsPriceSource.disbun,
                        onContact: () => _askVendor(price),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'Harga ditampilkan sesuai tanggal efektif yang dipublikasikan. Pastikan wilayah dan tanggal cocok sebelum transaksi.',
                  style: TextStyle(
                    color: SawitQColors.mutedText,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
  );
}

class _PriceFilterChip extends StatelessWidget {
  const _PriceFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
    selectedColor: SawitQColors.paleGreen,
    side: BorderSide(color: selected ? SawitQColors.leaf : SawitQColors.border),
  );
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({
    required this.price,
    required this.manageable,
    required this.onEdit,
    required this.onDelete,
    required this.canContact,
    required this.onContact,
  });
  final TbsPrice price;
  final bool manageable;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool canContact;
  final VoidCallback onContact;

  @override
  Widget build(BuildContext context) {
    final color = switch (price.source) {
      TbsPriceSource.pabrik => SawitQColors.forest,
      TbsPriceSource.lapak => SawitQColors.orangeDark,
      TbsPriceSource.disbun => const Color(0xFF355C9A),
    };
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: SawitQColors.surface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: SawitQColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    _SourceBadge(source: price.source, color: color),
                    if (price.region.isNotEmpty) ...[
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          price.region,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (manageable) ...[
                IconButton(
                  tooltip: 'Ubah harga',
                  visualDensity: VisualDensity.compact,
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 19),
                ),
                IconButton(
                  tooltip: 'Hapus harga',
                  visualDensity: VisualDensity.compact,
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline, size: 19),
                ),
              ],
            ],
          ),
          const SizedBox(height: 13),
          Text(
            'Rp ${formatThousands(price.pricePerKg)} / kg',
            style: TextStyle(
              color: color,
              fontSize: 23,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Berlaku ${_dateLabel(price.effectiveDate)}',
            style: const TextStyle(color: SawitQColors.mutedText, fontSize: 12),
          ),
          if (price.note.isNotEmpty) ...[
            const SizedBox(height: 9),
            Text(price.note, style: const TextStyle(height: 1.35)),
          ],
          if (canContact) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onContact,
                icon: const Icon(Icons.chat_rounded),
                label: Text('Tanya harga ke ${price.source.label}'),
                style: FilledButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.source, required this.color});
  final TbsPriceSource source;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      source.label,
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800),
    ),
  );
}

class _EmptyPriceState extends StatelessWidget {
  const _EmptyPriceState({required this.canPost, required this.onPost});
  final bool canPost;
  final VoidCallback onPost;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: SawitQColors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: SawitQColors.border),
    ),
    child: Column(
      children: [
        const Icon(
          Icons.price_change_outlined,
          size: 38,
          color: SawitQColors.leaf,
        ),
        const SizedBox(height: 10),
        const Text(
          'Belum ada harga TBS',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 5),
        Text(
            canPost ? 'Publikasikan harga terbaru dari akun Anda.' : 'Harga akan muncul setelah Pabrik, Lapak, atau owner memublikasikannya.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: SawitQColors.mutedText),
        ),
        if (canPost) ...[
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onPost,
            icon: const Icon(Icons.add),
            label: const Text('Publikasikan harga'),
          ),
        ],
      ],
    ),
  );
}

class _PriceDraft {
  const _PriceDraft(this.price, this.region, this.date, this.note);
  final double price;
  final String region;
  final DateTime date;
  final String note;
}

class _PriceEditorDialog extends StatefulWidget {
  const _PriceEditorDialog({required this.source, this.price});
  final TbsPriceSource source;
  final TbsPrice? price;

  @override
  State<_PriceEditorDialog> createState() => _PriceEditorDialogState();
}

class _PriceEditorDialogState extends State<_PriceEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _region;
  late final TextEditingController _note;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(
      text: widget.price == null
          ? ''
          : formatThousands(widget.price!.pricePerKg),
    );
    _region = TextEditingController(text: widget.price?.region ?? '');
    _note = TextEditingController(text: widget.price?.note ?? '');
    _date = widget.price?.effectiveDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _amount.dispose();
    _region.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      '${widget.price == null ? 'Publikasikan' : 'Ubah'} harga ${widget.source.label}',
    ),
    content: SizedBox(
      width: 420,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _amount,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [
                  ThousandsInputFormatter(allowDecimal: true),
                ],
                decoration: const InputDecoration(
                  labelText: 'Harga TBS per kg',
                  prefixText: 'Rp ',
                ),
                validator: (value) {
                  final amount = parseGroupedNumber(value ?? '');
                  return amount == null || amount <= 0
                      ? 'Masukkan harga lebih dari nol'
                      : null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _region,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Wilayah / nama lokasi',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Wilayah wajib diisi'
                    : null,
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tanggal berlaku'),
                subtitle: Text(_dateLabel(_date)),
                trailing: const Icon(Icons.calendar_month_outlined),
                onTap: _pickDate,
              ),
              TextFormField(
                controller: _note,
                maxLength: 500,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                ),
              ),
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
      FilledButton(onPressed: _submit, child: const Text('Simpan harga')),
    ],
  );

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date != null && mounted) setState(() => _date = date);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _PriceDraft(
        parseGroupedNumber(_amount.text)!,
        _region.text.trim(),
        _date,
        _note.text.trim(),
      ),
    );
  }
}

String _dateLabel(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
