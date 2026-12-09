import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../features/auth/models/user_profile.dart';
import '../../../features/shared/utils/number_format.dart';
import '../../../features/shared/utils/supabase_error_message.dart';
import '../../../theme/sawitq_theme.dart';
import '../data/marketplace_repository.dart';
import '../models/marketplace_models.dart';

class MarketplacePage extends StatefulWidget {
  const MarketplacePage({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<MarketplacePage> createState() => _MarketplacePageState();
}

class _MarketplacePageState extends State<MarketplacePage> {
  late final MarketplaceRepository _repository;
  final TextEditingController _searchController = TextEditingController();
  List<MarketplaceProduct> _products = const [];
  List<MarketplaceOrder> _orders = const [];
  MarketplaceCategory? _category;
  bool _loading = true;
  bool _busy = false;

  String get _role => widget.profile.role.databaseValue;
  bool get _canSell =>
      const {'petani_mandiri', 'kelompok', 'kud'}.contains(_role);
  bool get _canBuy => _canSell || const {'pabrik', 'lapak'}.contains(_role);

  @override
  void initState() {
    super.initState();
    _repository = MarketplaceRepository(Supabase.instance.client);
    _load();
    _searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _repository.fetchProducts(),
        _repository.fetchOrders(),
      ]);
      if (!mounted) return;
      setState(() {
        _products = results[0] as List<MarketplaceProduct>;
        _orders = results[1] as List<MarketplaceOrder>;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage(userFacingSupabaseError(error), isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? const Color(0xFF9B2C2C) : null,
        ),
      );
  }

  List<MarketplaceProduct> get _visibleProducts {
    final query = _searchController.text.trim().toLowerCase();
    return _products.where((product) {
      final visible =
          product.active || (_canSell && product.sellerId == widget.profile.id);
      final categoryMatches =
          _category == null || product.category == _category;
      final queryMatches =
          query.isEmpty ||
          product.name.toLowerCase().contains(query) ||
          product.description.toLowerCase().contains(query) ||
          product.category.label.toLowerCase().contains(query);
      return visible && categoryMatches && queryMatches;
    }).toList();
  }

  Future<void> _editProduct([MarketplaceProduct? product]) async {
    final draft = await showDialog<_ProductDraft>(
      context: context,
      builder: (context) => _ProductEditorDialog(product: product),
    );
    if (draft == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await _repository.saveProduct(
        id: product?.id,
        sellerId: widget.profile.id,
        name: draft.name,
        category: draft.category,
        description: draft.description,
        unit: draft.unit,
        price: draft.price,
        stock: draft.stock,
        active: draft.active,
      );
      _showMessage(
        product == null ? 'Produk berhasil ditambahkan.' : 'Produk diperbarui.',
      );
      await _load();
    } catch (error) {
      _showMessage(userFacingSupabaseError(error), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteProduct(MarketplaceProduct product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus produk?'),
        content: Text('“${product.name}” akan dihapus dari marketplace.'),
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
      await _repository.deleteProduct(product.id);
      _showMessage('Produk berhasil dihapus.');
      await _load();
    } catch (error) {
      _showMessage(userFacingSupabaseError(error), isError: true);
    }
  }

  Future<void> _placeOrder(MarketplaceProduct product) async {
    final draft = await showDialog<_OrderDraft>(
      context: context,
      builder: (context) => _OrderDialog(product: product),
    );
    if (draft == null || !mounted) return;
    try {
      await _repository.placeOrder(
        productId: product.id,
        quantity: draft.quantity,
        note: draft.note,
      );
      _showMessage('Pesanan dikirim kepada penjual.');
      await _load();
    } catch (error) {
      _showMessage(userFacingSupabaseError(error), isError: true);
    }
  }

  Future<void> _changeStatus(MarketplaceOrder order, String status) async {
    final prompt = switch (status) {
      'accepted' => 'Terima pesanan ini? Stok akan langsung dikurangi.',
      'rejected' => 'Tolak pesanan ini?',
      'completed' => 'Tandai pesanan ini selesai?',
      _ => 'Batalkan pesanan ini?',
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_statusLabel(status)),
        content: Text(prompt),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _repository.setOrderStatus(order.id, status);
      _showMessage('Status pesanan diperbarui.');
      await _load();
    } catch (error) {
      _showMessage(userFacingSupabaseError(error), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: const Text('Pasar SawitQ'),
            actions: [
              if (_canSell)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: IconButton.filled(
                    tooltip: 'Tambah produk',
                    onPressed: _busy ? null : () => _editProduct(),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ),
            ],
            bottom: const TabBar(
              tabs: [
                Tab(icon: Icon(Icons.storefront_outlined), text: 'Produk'),
                Tab(icon: Icon(Icons.receipt_long_outlined), text: 'Pesanan'),
              ],
            ),
          ),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : TabBarView(children: [_buildProductTab(), _buildOrdersTab()]),
        ),
      ),
    );
  }

  Widget _buildProductTab() {
    final products = _visibleProducts;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                colors: [SawitQColors.forest, SawitQColors.leaf],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Jual beli hasil & kebutuhan kebun',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        '${_products.where((item) => item.active).length} produk tersedia',
                        style: const TextStyle(color: Color(0xFFDCEADF)),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.eco_rounded,
                  color: Color(0xFFFFCB91),
                  size: 44,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Cari produk atau kebutuhan…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: _searchController.clear,
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              _CategoryChip(
                label: 'Semua',
                selected: _category == null,
                onSelected: () => setState(() => _category = null),
              ),
              for (final item in MarketplaceCategory.values)
                _CategoryChip(
                  label: item.label,
                  selected: _category == item,
                  onSelected: () => setState(() => _category = item),
                ),
            ],
          ),
          const SizedBox(height: 18),
          if (products.isEmpty)
            _EmptyState(
              icon: Icons.search_off_rounded,
              title: 'Produk belum ditemukan',
              subtitle: _searchController.text.isEmpty
                  ? 'Belum ada produk untuk kategori ini.'
                  : 'Coba kata kunci atau kategori lain.',
            )
          else
            ...products.map(
              (product) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ProductCard(
                  product: product,
                  isOwner: product.sellerId == widget.profile.id,
                  canBuy: _canBuy && product.sellerId != widget.profile.id,
                  onOrder: () => _placeOrder(product),
                  onEdit: () => _editProduct(product),
                  onDelete: () => _deleteProduct(product),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOrdersTab() {
    final userId = widget.profile.id;
    return RefreshIndicator(
      onRefresh: _load,
      child: _orders.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(24),
              children: const [
                SizedBox(height: 80),
                _EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'Belum ada pesanan',
                  subtitle: 'Pesanan jual dan beli Anda akan tampil di sini.',
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.all(18),
              itemCount: _orders.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final order = _orders[index];
                final isSeller = order.sellerId == userId;
                return _OrderCard(
                  order: order,
                  isSeller: isSeller,
                  onAction: (status) => _changeStatus(order, status),
                );
              },
            ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });
  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => onSelected(),
    selectedColor: SawitQColors.paleGreen,
    side: BorderSide(color: selected ? SawitQColors.leaf : SawitQColors.border),
    labelStyle: TextStyle(
      color: selected ? SawitQColors.forest : SawitQColors.mutedText,
      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
    ),
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.isOwner,
    required this.canBuy,
    required this.onOrder,
    required this.onEdit,
    required this.onDelete,
  });
  final MarketplaceProduct product;
  final bool isOwner;
  final bool canBuy;
  final VoidCallback onOrder;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final price = product.price % 1 == 0
        ? formatThousands(product.price.toInt())
        : formatThousands(product.price, decimals: 2);
    final stock = product.stock % 1 == 0
        ? formatThousands(product.stock.toInt())
        : formatThousands(product.stock, decimals: 2);
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: SawitQColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SawitQColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: SawitQColors.paleGreen,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  product.category == MarketplaceCategory.hasilKebun
                      ? Icons.grass_rounded
                      : Icons.agriculture_rounded,
                  color: SawitQColors.forest,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      product.category.label,
                      style: const TextStyle(
                        color: SawitQColors.mutedText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (!product.active)
                const _StatusPill(
                  label: 'Nonaktif',
                  color: SawitQColors.mutedText,
                )
              else if (isOwner)
                const _StatusPill(
                  label: 'Produk Anda',
                  color: SawitQColors.forest,
                ),
            ],
          ),
          if (product.description.isNotEmpty) ...[
            const SizedBox(height: 13),
            Text(
              product.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: SawitQColors.mutedText,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Rp $price / ${product.unit}',
                  style: const TextStyle(
                    color: SawitQColors.forest,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
              Text(
                'Stok $stock ${product.unit}',
                style: const TextStyle(
                  color: SawitQColors.mutedText,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          if (isOwner || canBuy) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                if (isOwner) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Ubah'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    onPressed: onDelete,
                    tooltip: 'Hapus produk',
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Color(0xFF9B2C2C),
                    ),
                  ),
                ] else if (canBuy)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: product.active && product.stock > 0
                          ? onOrder
                          : null,
                      icon: const Icon(Icons.shopping_bag_outlined),
                      label: const Text('Pesan'),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.isSeller,
    required this.onAction,
  });
  final MarketplaceOrder order;
  final bool isSeller;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    final statusColor = switch (order.status) {
      'accepted' => SawitQColors.forest,
      'completed' => const Color(0xFF39724A),
      'rejected' || 'cancelled' => const Color(0xFF9B2C2C),
      _ => SawitQColors.orangeDark,
    };
    final quantity = order.quantity % 1 == 0
        ? formatThousands(order.quantity.toInt())
        : formatThousands(order.quantity, decimals: 2);
    final total = order.total % 1 == 0
        ? formatThousands(order.total.toInt())
        : formatThousands(order.total, decimals: 2);
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: SawitQColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SawitQColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.productName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
              _StatusPill(
                label: _statusLabel(order.status),
                color: statusColor,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${isSeller ? 'Pembeli' : 'Penjual'} • ${_shortId(isSeller ? order.buyerId : order.sellerId)}',
            style: const TextStyle(color: SawitQColors.mutedText, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Text(
            '$quantity ${order.productUnit}  ×  Rp ${_formatMoney(order.unitPrice)}',
            style: const TextStyle(color: SawitQColors.mutedText),
          ),
          const SizedBox(height: 5),
          Text(
            'Total  Rp $total',
            style: const TextStyle(
              color: SawitQColors.forest,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (order.note.isNotEmpty) ...[
            const SizedBox(height: 9),
            Text(
              'Catatan: ${order.note}',
              style: const TextStyle(color: SawitQColors.mutedText),
            ),
          ],
          const SizedBox(height: 5),
          Text(
            _dateLabel(order.createdAt),
            style: const TextStyle(color: SawitQColors.mutedText, fontSize: 11),
          ),
          if (order.status == 'pending' ||
              (isSeller && order.status == 'accepted')) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (isSeller && order.status == 'pending') ...[
                  FilledButton(
                    onPressed: () => onAction('accepted'),
                    child: const Text('Terima'),
                  ),
                  OutlinedButton(
                    onPressed: () => onAction('rejected'),
                    child: const Text('Tolak'),
                  ),
                ],
                if (isSeller && order.status == 'accepted')
                  FilledButton(
                    onPressed: () => onAction('completed'),
                    child: const Text('Selesaikan'),
                  ),
                if (!isSeller && order.status == 'pending')
                  OutlinedButton(
                    onPressed: () => onAction('cancelled'),
                    child: const Text('Batalkan pesanan'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
    decoration: BoxDecoration(
      color: SawitQColors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: SawitQColors.border),
    ),
    child: Column(
      children: [
        Icon(icon, size: 38, color: SawitQColors.leaf),
        const SizedBox(height: 12),
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(color: SawitQColors.mutedText),
        ),
      ],
    ),
  );
}

class _ProductDraft {
  const _ProductDraft({
    required this.name,
    required this.category,
    required this.description,
    required this.unit,
    required this.price,
    required this.stock,
    required this.active,
  });
  final String name;
  final MarketplaceCategory category;
  final String description;
  final String unit;
  final double price;
  final double stock;
  final bool active;
}

class _ProductEditorDialog extends StatefulWidget {
  const _ProductEditorDialog({this.product});
  final MarketplaceProduct? product;
  @override
  State<_ProductEditorDialog> createState() => _ProductEditorDialogState();
}

class _ProductEditorDialogState extends State<_ProductEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _unit;
  late final TextEditingController _price;
  late final TextEditingController _stock;
  late MarketplaceCategory _category;
  late bool _active;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _name = TextEditingController(text: product?.name ?? '');
    _description = TextEditingController(text: product?.description ?? '');
    _unit = TextEditingController(text: product?.unit ?? 'kg');
    _price = TextEditingController(
      text: product == null ? '' : _inputNumber(product.price),
    );
    _stock = TextEditingController(
      text: product == null ? '' : _inputNumber(product.stock),
    );
    _category = product?.category ?? MarketplaceCategory.hasilKebun;
    _active = product?.active ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _unit.dispose();
    _price.dispose();
    _stock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.product == null ? 'Tambah produk' : 'Ubah produk'),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Nama produk'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Nama produk wajib diisi'
                    : null,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<MarketplaceCategory>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: MarketplaceCategory.values
                    .map(
                      (item) => DropdownMenuItem(
                        value: item,
                        child: Text(item.label),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    setState(() => _category = value ?? _category),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _description,
                maxLines: 3,
                maxLength: 2000,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi (opsional)',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _unit,
                      maxLength: 32,
                      decoration: const InputDecoration(labelText: 'Satuan'),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Wajib'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _stock,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: const [
                        ThousandsInputFormatter(allowDecimal: true),
                      ],
                      decoration: const InputDecoration(labelText: 'Stok'),
                      validator: (value) =>
                          _validNumber(value, positive: false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [
                  ThousandsInputFormatter(allowDecimal: true),
                ],
                decoration: const InputDecoration(
                  labelText: 'Harga per satuan',
                  prefixText: 'Rp ',
                ),
                validator: (value) => _validNumber(value, positive: true),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tampilkan di marketplace'),
                value: _active,
                onChanged: (value) => setState(() => _active = value),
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
      FilledButton(onPressed: _submit, child: const Text('Simpan produk')),
    ],
  );

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _ProductDraft(
        name: _name.text.trim(),
        category: _category,
        description: _description.text,
        unit: _unit.text.trim(),
        price: parseGroupedNumber(_price.text)!,
        stock: parseGroupedNumber(_stock.text)!,
        active: _active,
      ),
    );
  }
}

class _OrderDraft {
  const _OrderDraft(this.quantity, this.note);
  final double quantity;
  final String note;
}

class _OrderDialog extends StatefulWidget {
  const _OrderDialog({required this.product});
  final MarketplaceProduct product;
  @override
  State<_OrderDialog> createState() => _OrderDialogState();
}

class _OrderDialogState extends State<_OrderDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantity = TextEditingController(text: '1');
  final _note = TextEditingController();

  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Pesan ${widget.product.name}'),
    content: SizedBox(
      width: 400,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Stok tersedia: ${_inputNumber(widget.product.stock)} ${widget.product.unit}',
              style: const TextStyle(color: SawitQColors.mutedText),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _quantity,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: const [
                ThousandsInputFormatter(allowDecimal: true),
              ],
              decoration: InputDecoration(
                labelText: 'Jumlah (${widget.product.unit})',
              ),
              validator: (value) {
                final quantity = parseGroupedNumber(value ?? '');
                if (quantity == null || quantity <= 0) {
                  return 'Masukkan jumlah lebih dari nol';
                }
                if (quantity > widget.product.stock) {
                  return 'Melebihi stok tersedia';
                }
                return null;
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _note,
              maxLength: 1000,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Catatan untuk penjual (opsional)',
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
      FilledButton(
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          Navigator.pop(
            context,
            _OrderDraft(parseGroupedNumber(_quantity.text)!, _note.text),
          );
        },
        child: const Text('Kirim pesanan'),
      ),
    ],
  );
}

String? _validNumber(String? value, {required bool positive}) {
  final number = parseGroupedNumber(value ?? '');
  if (number == null || number < 0 || (positive && number == 0)) {
    return positive
        ? 'Masukkan harga lebih dari nol'
        : 'Masukkan stok nol atau lebih';
  }
  return null;
}

String _inputNumber(double value) => value % 1 == 0
    ? value.toInt().toString()
    : value.toString().replaceAll('.', ',');

String _formatMoney(double value) => value % 1 == 0
    ? formatThousands(value.toInt())
    : formatThousands(value, decimals: 2);

String _shortId(String id) => id.length > 8 ? id.substring(0, 8) : id;

String _dateLabel(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';

String _statusLabel(String status) => switch (status) {
  'pending' => 'Menunggu',
  'accepted' => 'Diterima',
  'rejected' => 'Ditolak',
  'completed' => 'Selesai',
  'cancelled' => 'Dibatalkan',
  _ => status,
};
