import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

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
  final Map<String, _CartLine> _cart = {};
  MarketplaceCategory? _category;
  bool _discountsOnly = false;
  bool _loading = true;
  bool _busy = false;

  String get _role => widget.profile.role.databaseValue;
  bool get _canSell =>
      const {'petani_mandiri', 'kelompok', 'kud'}.contains(_role);
  bool get _canBuy => _canSell || const {'pabrik', 'lapak'}.contains(_role);
  int get _cartItemCount =>
      _cart.values.fold(0, (total, line) => total + line.quantity.ceil());
  double get _cartTotal => _cart.values.fold(
    0,
    (total, line) => total + line.product.price * line.quantity,
  );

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
        _cart.removeWhere((id, line) {
          final latest = _products
              .where((product) => product.id == id)
              .firstOrNull;
          return latest == null || !latest.active || latest.stock <= 0;
        });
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
      final discountMatches =
          !_discountsOnly ||
          (product.originalPrice != null &&
              product.originalPrice! > product.price);
      final queryMatches =
          query.isEmpty ||
          product.name.toLowerCase().contains(query) ||
          product.description.toLowerCase().contains(query) ||
          product.category.label.toLowerCase().contains(query);
      return visible && categoryMatches && queryMatches && discountMatches;
    }).toList();
  }

  Future<void> _editProduct([MarketplaceProduct? product]) async {
    final draft = await showDialog<_ProductDraft>(
      context: context,
      builder: (context) =>
          _ProductEditorDialog(sellerId: widget.profile.id, product: product),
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
        originalPrice: draft.originalPrice,
        imageUrl: draft.imageUrl,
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

  Future<void> _addToCart(MarketplaceProduct product) async {
    final quantity = await showDialog<double>(
      context: context,
      builder: (context) => _CartQuantityDialog(product: product),
    );
    if (quantity == null || !mounted) return;
    final existing = _cart[product.id]?.quantity ?? 0;
    if (existing + quantity > product.stock) {
      _showMessage(
        'Jumlah di keranjang melebihi stok tersedia.',
        isError: true,
      );
      return;
    }
    setState(() {
      _cart[product.id] = _CartLine(
        product: product,
        quantity: existing + quantity,
      );
    });
    _showMessage('${product.name} ditambahkan ke keranjang.');
  }

  Future<void> _openCart() async {
    final result = await Navigator.of(context).push<_CartCheckout>(
      MaterialPageRoute(
        builder: (_) => _CartPage(
          lines: _cart.values.toList(),
          onLinesChanged: (lines) => setState(() {
            _cart
              ..clear()
              ..addEntries(
                lines.map((line) => MapEntry(line.product.id, line)),
              );
          }),
        ),
      ),
    );
    if (result != null && mounted) await _checkoutCart(result);
  }

  Future<void> _checkoutCart(_CartCheckout checkout) async {
    if (checkout.lines.isEmpty) return;
    setState(() => _busy = true);
    var succeeded = 0;
    Object? firstError;
    for (final line in checkout.lines) {
      try {
        await _repository.placeOrder(
          productId: line.product.id,
          quantity: line.quantity,
          note: checkout.note,
        );
        _cart.remove(line.product.id);
        succeeded++;
      } catch (error) {
        firstError ??= error;
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (firstError == null) {
      _showMessage('$succeeded pesanan berhasil dikirim ke penjual.');
    } else if (succeeded > 0) {
      _showMessage(
        '$succeeded pesanan terkirim. Sebagian item gagal: ${_orderErrorMessage(firstError)}',
        isError: true,
      );
    } else {
      _showMessage(_orderErrorMessage(firstError), isError: true);
    }
    await _load();
  }

  String _orderErrorMessage(Object? error) {
    if (error == null) return 'Pesanan tidak dapat dibuat. Coba lagi.';
    if (error.toString().contains(
          'This role cannot place marketplace orders',
        ) ||
        error.toString().contains(
          'SawitQ profile is required to place marketplace orders',
        )) {
      return 'Role aplikasi terbaca ${widget.profile.role.label}, tetapi fungsi pesanan di Supabase masih belum sinkron. Jalankan migration 20261210120000_marketplace_order_role_sync.sql pada project Supabase yang digunakan aplikasi, lalu coba lagi.';
    }
    return userFacingSupabaseError(error);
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

  Future<void> _contactBuyerOnWhatsApp(MarketplaceOrder order) async {
    final digits = order.buyerWhatsAppDigits;
    if (digits == null) {
      _showMessage('Nomor WhatsApp pembeli belum tersedia.', isError: true);
      return;
    }
    final message = Uri.encodeComponent(
      'Halo ${order.buyerDisplayName}, saya menghubungi terkait pesanan '
      '${order.productName} sebanyak ${order.quantity} ${order.productUnit}. '
      'Mari diskusikan detail produk dan pengirimannya.',
    );
    final uri = Uri.parse('https://wa.me/$digits?text=$message');
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        _showMessage('WhatsApp tidak dapat dibuka.', isError: true);
      }
    } catch (error) {
      if (mounted) {
        _showMessage('WhatsApp tidak dapat dibuka: $error', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(
          title: const Text('Pasar SawitQ'),
          actions: [
            if (_canBuy)
              IconButton(
                tooltip: 'Keranjang ($_cartItemCount)',
                onPressed: _openCart,
                icon: Badge(
                  isLabelVisible: _cartItemCount > 0,
                  label: Text('$_cartItemCount'),
                  child: const Icon(Icons.shopping_cart_outlined),
                ),
              ),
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

  Widget _buildProductTab() {
    final products = _visibleProducts;
    final discountedCount = _products
        .where(
          (product) =>
              product.active &&
              product.originalPrice != null &&
              product.originalPrice! > product.price,
        )
        .length;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 17, 16, 17),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                colors: [Color(0xFFF0F7F1), Color(0xFFE2F0E5)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(color: const Color(0xFFDCE9DE)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PASAR SAWITQ',
                        style: TextStyle(
                          color: SawitQColors.leaf,
                          fontSize: 10,
                          letterSpacing: 1.15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Kebutuhan kebun,\nlebih mudah ditemukan',
                        style: TextStyle(
                          color: SawitQColors.forest,
                          fontSize: 17,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        '${_products.where((item) => item.active).length} produk dari penjual marketplace',
                        style: const TextStyle(
                          color: SawitQColors.mutedText,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 66,
                  height: 66,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .8),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.storefront_rounded,
                    color: SawitQColors.forest,
                    size: 32,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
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
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _CategoryChip(
                  label: 'Semua',
                  selected: _category == null,
                  onSelected: () => setState(() => _category = null),
                ),
                for (final item in MarketplaceCategory.values)
                  Padding(
                    padding: const EdgeInsets.only(left: 7),
                    child: _CategoryChip(
                      label: item.label,
                      selected: _category == item,
                      onSelected: () => setState(() => _category = item),
                    ),
                  ),
              ],
            ),
          ),
          if (_canBuy && _cart.isNotEmpty) ...[
            const SizedBox(height: 12),
            _CartSummaryBar(
              itemCount: _cartItemCount,
              total: _cartTotal,
              onTap: _openCart,
            ),
          ],
          if (discountedCount > 0) ...[
            const SizedBox(height: 14),
            _DealsBanner(
              dealCount: discountedCount,
              selected: _discountsOnly,
              onTap: () => setState(() => _discountsOnly = !_discountsOnly),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Pilihan produk',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                '${products.length} produk',
                style: const TextStyle(
                  color: SawitQColors.mutedText,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (products.isEmpty)
            _EmptyState(
              icon: Icons.search_off_rounded,
              title: 'Produk belum ditemukan',
              subtitle: _searchController.text.isEmpty
                  ? 'Belum ada produk untuk kategori ini.'
                  : 'Coba kata kunci atau kategori lain.',
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 1000
                    ? 4
                    : constraints.maxWidth >= 640
                    ? 3
                    : 2;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: products.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    mainAxisExtent: columns == 4
                        ? 420
                        : columns == 3
                        ? 380
                        : 348,
                  ),
                  itemBuilder: (context, index) {
                    final product = products[index];
                    return _ProductCard(
                      product: product,
                      isOwner: product.sellerId == widget.profile.id,
                      canBuy: _canBuy && product.sellerId != widget.profile.id,
                      onAddToCart: () => _addToCart(product),
                      onEdit: () => _editProduct(product),
                      onDelete: () => _deleteProduct(product),
                    );
                  },
                );
              },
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
                  onContactBuyer: () => _contactBuyerOnWhatsApp(order),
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

class _DealsBanner extends StatelessWidget {
  const _DealsBanner({
    required this.dealCount,
    required this.selected,
    required this.onTap,
  });

  final int dealCount;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFFFF3E9),
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFFFFE4CC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.local_offer_rounded,
                color: Color(0xFFB85A2A),
                size: 19,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Harga spesial untuk kebun',
                    style: TextStyle(
                      color: SawitQColors.text,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    selected
                        ? 'Filter diskon aktif · ketuk untuk reset'
                        : '$dealCount produk diskon · ketuk untuk lihat',
                    style: const TextStyle(
                      color: SawitQColors.mutedText,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, size: 18),
          ],
        ),
      ),
    ),
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.isOwner,
    required this.canBuy,
    required this.onAddToCart,
    required this.onEdit,
    required this.onDelete,
  });

  final MarketplaceProduct product;
  final bool isOwner;
  final bool canBuy;
  final VoidCallback onAddToCart;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final discountPercent =
        product.originalPrice != null && product.originalPrice! > product.price
        ? ((product.originalPrice! - product.price) /
                  product.originalPrice! *
                  100)
              .round()
        : 0;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: SawitQColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: SawitQColors.border),
        boxShadow: [
          BoxShadow(
            color: SawitQColors.forest.withValues(alpha: .035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1.3,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  product.imageUrl == null
                      ? _ProductImagePlaceholder(isOwner: isOwner)
                      : Image.network(
                          product.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              _ProductImagePlaceholder(isOwner: isOwner),
                        ),
                  if (discountPercent > 0)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFB63D32),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '-$discountPercent%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  if (!product.active || isOwner)
                    Positioned(
                      right: 7,
                      top: 7,
                      child: _StatusPill(
                        label: product.active ? 'Produk Anda' : 'Nonaktif',
                        color: product.active
                            ? SawitQColors.forest
                            : SawitQColors.mutedText,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            product.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              Expanded(
                child: Text(
                  product.category.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SawitQColors.mutedText,
                    fontSize: 10,
                  ),
                ),
              ),
              Text(
                'Stok ${_inputNumber(product.stock)}',
                style: const TextStyle(
                  color: SawitQColors.mutedText,
                  fontSize: 9,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'Rp ${_formatMoney(product.price)} / ${product.unit}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: SawitQColors.forest,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (discountPercent > 0)
            Text(
              'Rp ${_formatMoney(product.originalPrice!)} / ${product.unit}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: SawitQColors.mutedText,
                fontSize: 9,
                decoration: TextDecoration.lineThrough,
              ),
            )
          else
            Text(
              'per ${product.unit}',
              style: const TextStyle(
                color: SawitQColors.mutedText,
                fontSize: 9,
              ),
            ),
          if (product.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              product.description,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: SawitQColors.mutedText,
                fontSize: 9,
              ),
            ),
          ],
          const Spacer(),
          if (isOwner || canBuy) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                if (isOwner) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 14),
                      label: const Text('Ubah', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                  const SizedBox(width: 5),
                  IconButton(
                    onPressed: onDelete,
                    tooltip: 'Hapus produk',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.delete_outline_rounded, size: 19),
                  ),
                ] else if (canBuy)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: product.active && product.stock > 0
                          ? onAddToCart
                          : null,
                      icon: const Icon(
                        Icons.add_shopping_cart_rounded,
                        size: 16,
                      ),
                      label: const Text(
                        'Tambah',
                        style: TextStyle(fontSize: 11),
                      ),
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

class _CartSummaryBar extends StatelessWidget {
  const _CartSummaryBar({
    required this.itemCount,
    required this.total,
    required this.onTap,
  });

  final int itemCount;
  final double total;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: SawitQColors.paleGreen,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            const Icon(
              Icons.shopping_cart_checkout,
              color: SawitQColors.forest,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$itemCount item di keranjang',
                    style: const TextStyle(
                      color: SawitQColors.forest,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Subtotal Rp ${_formatMoney(total)}',
                    style: const TextStyle(
                      color: SawitQColors.mutedText,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: SawitQColors.forest),
          ],
        ),
      ),
    ),
  );
}

class _ProductImagePlaceholder extends StatelessWidget {
  const _ProductImagePlaceholder({required this.isOwner});

  final bool isOwner;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [Color(0xFFE9F2EA), Color(0xFFDCEBDD)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(
          Icons.add_photo_alternate_outlined,
          size: 38,
          color: SawitQColors.forest,
        ),
        const SizedBox(height: 7),
        Text(
          isOwner ? 'Tambahkan foto produk' : 'Foto produk belum tersedia',
          style: const TextStyle(
            color: SawitQColors.forest,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.isSeller,
    required this.onAction,
    required this.onContactBuyer,
  });
  final MarketplaceOrder order;
  final bool isSeller;
  final ValueChanged<String> onAction;
  final VoidCallback onContactBuyer;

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
          if (isSeller)
            _BuyerOrderContact(order: order, onContact: onContactBuyer)
          else
            Text(
              'Penjual • ${_shortId(order.sellerId)}',
              style: const TextStyle(
                color: SawitQColors.mutedText,
                fontSize: 12,
              ),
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

class _BuyerOrderContact extends StatelessWidget {
  const _BuyerOrderContact({required this.order, required this.onContact});

  final MarketplaceOrder order;
  final VoidCallback onContact;

  @override
  Widget build(BuildContext context) {
    final organization = order.buyerOrganizationName?.trim() ?? '';
    final name = order.buyerName?.trim() ?? '';
    final phone = order.buyerPhone?.trim() ?? '';
    return Container(
      margin: const EdgeInsets.only(top: 2),
      padding: const EdgeInsets.fromLTRB(10, 9, 8, 9),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F7F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE1EBE2)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: SawitQColors.paleGreen,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.person_outline_rounded,
              color: SawitQColors.forest,
              size: 19,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  organization.isNotEmpty
                      ? organization
                      : order.buyerDisplayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SawitQColors.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (organization.isNotEmpty && name.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SawitQColors.mutedText,
                      fontSize: 10,
                    ),
                  ),
                ],
                const SizedBox(height: 2),
                Text(
                  phone.isEmpty ? 'Nomor WhatsApp belum dicantumkan' : phone,
                  style: TextStyle(
                    color: phone.isEmpty
                        ? SawitQColors.mutedText
                        : SawitQColors.forest,
                    fontSize: 10,
                    fontWeight: phone.isEmpty
                        ? FontWeight.w400
                        : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filled(
            tooltip: 'Hubungi pembeli lewat WhatsApp',
            onPressed: order.buyerWhatsAppDigits == null ? null : onContact,
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFF25D366),
              foregroundColor: Colors.white,
              disabledBackgroundColor: SawitQColors.border,
            ),
            icon: const Icon(Icons.chat_rounded, size: 18),
          ),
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
    required this.originalPrice,
    required this.imageUrl,
    required this.stock,
    required this.active,
  });
  final String name;
  final MarketplaceCategory category;
  final String description;
  final String unit;
  final double price;
  final double? originalPrice;
  final String? imageUrl;
  final double stock;
  final bool active;
}

class _ProductEditorDialog extends StatefulWidget {
  const _ProductEditorDialog({required this.sellerId, this.product});

  final String sellerId;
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
  late final TextEditingController _originalPrice;
  late final TextEditingController _imageUrl;
  late final TextEditingController _stock;
  late MarketplaceCategory _category;
  late bool _active;
  bool _uploadingImage = false;
  String? _imageUploadError;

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
    _originalPrice = TextEditingController(
      text: product?.originalPrice == null
          ? ''
          : _inputNumber(product!.originalPrice!),
    );
    _imageUrl = TextEditingController(text: product?.imageUrl ?? '');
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
    _originalPrice.dispose();
    _imageUrl.dispose();
    _stock.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 86,
      maxWidth: 1800,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _uploadingImage = true;
      _imageUploadError = null;
    });
    try {
      final nameParts = picked.name.toLowerCase().split('.');
      final extension = nameParts.length > 1 ? nameParts.last : 'jpg';
      const contentTypes = {
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'webp': 'image/webp',
      };
      final contentType = contentTypes[extension];
      if (contentType == null) {
        throw const FormatException('Pilih gambar JPG, PNG, atau WebP.');
      }
      final storage = Supabase.instance.client.storage.from(
        'marketplace-product-images',
      );
      final path =
          '${widget.sellerId}/${DateTime.now().microsecondsSinceEpoch}.$extension';
      await storage.uploadBinary(
        path,
        await picked.readAsBytes(),
        fileOptions: FileOptions(contentType: contentType),
      );
      if (!mounted) return;
      setState(() => _imageUrl.text = storage.getPublicUrl(path));
    } catch (error) {
      if (!mounted) return;
      setState(() => _imageUploadError = userFacingSupabaseError(error));
    } finally {
      if (mounted) setState(() => _uploadingImage = false);
    }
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
              if (_imageUrl.text.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      _imageUrl.text.trim(),
                      height: 130,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const _ProductImagePlaceholder(isOwner: true),
                    ),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: _uploadingImage ? null : _pickAndUploadImage,
                icon: _uploadingImage
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_photo_alternate_outlined),
                label: Text(
                  _uploadingImage ? 'Mengunggah foto…' : 'Pilih foto produk',
                ),
              ),
              if (_imageUploadError != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _imageUploadError!,
                    style: const TextStyle(
                      color: Color(0xFF9B2C2C),
                      fontSize: 11,
                    ),
                  ),
                ),
              TextFormField(
                controller: _imageUrl,
                keyboardType: TextInputType.url,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Atau masukkan URL foto (opsional)',
                  hintText: 'https://…',
                  prefixIcon: Icon(Icons.link_rounded),
                ),
                validator: (value) {
                  final url = value?.trim() ?? '';
                  if (url.isEmpty) return null;
                  final uri = Uri.tryParse(url);
                  if (uri == null ||
                      !uri.hasScheme ||
                      !const {'http', 'https'}.contains(uri.scheme)) {
                    return 'Masukkan URL gambar http atau https';
                  }
                  return null;
                },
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
              const SizedBox(height: 10),
              TextFormField(
                controller: _originalPrice,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: const [
                  ThousandsInputFormatter(allowDecimal: true),
                ],
                decoration: const InputDecoration(
                  labelText: 'Harga sebelum diskon (opsional)',
                  prefixText: 'Rp ',
                  helperText: 'Isi untuk menampilkan harga coret dan diskon.',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) return null;
                  final original = parseGroupedNumber(value);
                  final current = parseGroupedNumber(_price.text);
                  if (original == null || original <= 0) {
                    return 'Masukkan harga normal yang valid';
                  }
                  if (current != null && original <= current) {
                    return 'Harga normal harus lebih tinggi dari harga jual';
                  }
                  return null;
                },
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
      FilledButton(
        onPressed: _uploadingImage ? null : _submit,
        child: const Text('Simpan produk'),
      ),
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
        originalPrice: _originalPrice.text.trim().isEmpty
            ? null
            : parseGroupedNumber(_originalPrice.text),
        imageUrl: _imageUrl.text.trim().isEmpty ? null : _imageUrl.text.trim(),
        stock: parseGroupedNumber(_stock.text)!,
        active: _active,
      ),
    );
  }
}

class _CartLine {
  const _CartLine({required this.product, required this.quantity});

  final MarketplaceProduct product;
  final double quantity;

  _CartLine withQuantity(double value) =>
      _CartLine(product: product, quantity: value);
}

class _CartCheckout {
  const _CartCheckout({required this.lines, required this.note});

  final List<_CartLine> lines;
  final String note;
}

class _CartQuantityDialog extends StatefulWidget {
  const _CartQuantityDialog({required this.product});
  final MarketplaceProduct product;

  @override
  State<_CartQuantityDialog> createState() => _CartQuantityDialogState();
}

class _CartQuantityDialogState extends State<_CartQuantityDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantity = TextEditingController(text: '1');

  @override
  dispose() {
    _quantity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Tambah ke keranjang'),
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
          Navigator.pop(context, parseGroupedNumber(_quantity.text)!);
        },
        child: const Text('Tambah'),
      ),
    ],
  );
}

class _CartPage extends StatefulWidget {
  const _CartPage({required this.lines, required this.onLinesChanged});

  final List<_CartLine> lines;
  final ValueChanged<List<_CartLine>> onLinesChanged;

  @override
  State<_CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<_CartPage> {
  late List<_CartLine> _lines;
  final _noteController = TextEditingController();

  double get _total => _lines.fold(
    0,
    (total, line) => total + line.product.price * line.quantity,
  );

  @override
  void initState() {
    super.initState();
    _lines = List.of(widget.lines);
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _updateLine(String productId, double quantity) {
    setState(() {
      if (quantity <= 0) {
        _lines.removeWhere((line) => line.product.id == productId);
      } else {
        _lines = _lines
            .map(
              (line) => line.product.id == productId
                  ? line.withQuantity(quantity.clamp(0, line.product.stock))
                  : line,
            )
            .toList();
      }
    });
    widget.onLinesChanged(_lines);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('Keranjang (${_lines.length})'),
      actions: [
        if (_lines.isNotEmpty)
          TextButton(
            onPressed: () {
              setState(_lines.clear);
              widget.onLinesChanged(_lines);
            },
            child: const Text('Kosongkan'),
          ),
      ],
    ),
    body: _lines.isEmpty
        ? const Center(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: _EmptyState(
                icon: Icons.shopping_cart_outlined,
                title: 'Keranjang masih kosong',
                subtitle:
                    'Tambahkan hasil kebun atau kebutuhan kebun untuk mulai berbelanja.',
              ),
            ),
          )
        : ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            children: [
              for (final line in _lines) ...[
                _CartItemCard(
                  line: line,
                  onQuantityChanged: (quantity) =>
                      _updateLine(line.product.id, quantity),
                  onRemove: () => _updateLine(line.product.id, 0),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 4),
              TextField(
                controller: _noteController,
                maxLength: 1000,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Catatan untuk penjual (opsional)',
                  hintText: 'Contoh: waktu pengambilan atau kebutuhan khusus',
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Setiap produk akan dikirim sebagai pesanan terpisah kepada penjualnya.',
                style: TextStyle(
                  color: SawitQColors.mutedText,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: SawitQColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: SawitQColors.border),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Subtotal produk',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      'Rp ${_formatMoney(_total)}',
                      style: const TextStyle(
                        color: SawitQColors.forest,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
    bottomNavigationBar: _lines.isEmpty
        ? null
        : SafeArea(
            minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton.icon(
              onPressed: () => Navigator.pop(
                context,
                _CartCheckout(
                  lines: List.of(_lines),
                  note: _noteController.text.trim(),
                ),
              ),
              icon: const Icon(Icons.lock_outline_rounded),
              label: Text('Buat pesanan · Rp ${_formatMoney(_total)}'),
            ),
          ),
  );
}

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({
    required this.line,
    required this.onQuantityChanged,
    required this.onRemove,
  });

  final _CartLine line;
  final ValueChanged<double> onQuantityChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: SawitQColors.surface,
      borderRadius: BorderRadius.circular(18),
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
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                line.product.category == MarketplaceCategory.hasilKebun
                    ? Icons.grass_rounded
                    : Icons.agriculture_rounded,
                color: SawitQColors.forest,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line.product.name,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Rp ${_formatMoney(line.product.price)} / ${line.product.unit}',
                    style: const TextStyle(
                      color: SawitQColors.forest,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Hapus item',
              onPressed: onRemove,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              'Stok ${_inputNumber(line.product.stock)} ${line.product.unit}',
              style: const TextStyle(
                color: SawitQColors.mutedText,
                fontSize: 11,
              ),
            ),
            const Spacer(),
            IconButton.outlined(
              visualDensity: VisualDensity.compact,
              onPressed: () => onQuantityChanged(line.quantity - 1),
              icon: const Icon(Icons.remove_rounded, size: 18),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                '${_inputNumber(line.quantity)} ${line.product.unit}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton.outlined(
              visualDensity: VisualDensity.compact,
              onPressed: line.quantity >= line.product.stock
                  ? null
                  : () => onQuantityChanged(line.quantity + 1),
              icon: const Icon(Icons.add_rounded, size: 18),
            ),
          ],
        ),
        const Divider(height: 18),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            'Jumlah  Rp ${_formatMoney(line.product.price * line.quantity)}',
            style: const TextStyle(
              color: SawitQColors.forest,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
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
