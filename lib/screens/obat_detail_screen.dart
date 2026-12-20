import 'package:material_ui/material_ui.dart';

import '../config/api_config.dart';
import '../config/app_theme.dart';
import '../models/medicine.dart';
import '../services/cart_service.dart';
import '../utils/currency_formatter.dart';
import '../widgets/shimmer_skeleton.dart';
import 'upload_resep_screen.dart';

class ObatDetailScreen extends StatefulWidget {
  final Medicine obat;
  final String? heroTag;

  const ObatDetailScreen({
    super.key,
    required this.obat,
    this.heroTag,
  });

  @override
  State<ObatDetailScreen> createState() => _ObatDetailScreenState();
}

class _ObatDetailScreenState extends State<ObatDetailScreen> {
  int _quantity = 1;

  Medicine get obat => widget.obat;

  int get _maxQuantity => obat.stokTotal > 0 ? obat.stokTotal : 1;

  void _decrement() {
    if (_quantity <= 1) return;
    setState(() => _quantity--);
  }

  void _increment() {
    if (_quantity >= _maxQuantity) return;
    setState(() => _quantity++);
  }

  Future<void> _addToCartRegular() async {
    try {
      await CartService.addToCart(obat, quantity: _quantity);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${obat.nama} ($_quantity) masuk keranjang!'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal memasukkan ke keranjang'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _addToCartLocked() async {
    try {
      await CartService.addToCart(obat, quantity: _quantity);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${obat.nama} ($_quantity) masuk keranjang dalam kondisi terkunci. Unggah resep untuk validasi staf.',
          ),
          backgroundColor: Colors.orange.shade800,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal memasukkan ke keranjang'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _openUploadResep() async {
    await CartService.addToCart(obat, quantity: _quantity);
    if (!mounted) return;
    final resepId = await Navigator.push<int?>(
      context,
      MaterialPageRoute(
        builder: (context) => UploadResepScreen(
          obat: obat,
          obatId: obat.id.toString(),
          namaObat: obat.nama,
          returnResepId: true,
        ),
      ),
    );
    if (resepId != null) {
      await CartService.ensureItemWithResep(
        obat,
        resepId,
        quantity: _quantity,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final imageUrl = obat.fotoUrl;
    final String effectiveHeroTag =
        widget.heroTag ?? 'obat-image-${obat.id}';
    final double subtotal = obat.harga * _quantity;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Detail Obat',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Hero(
              tag: effectiveHeroTag,
              child: Container(
                width: double.infinity,
                height: 250,
                color: isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF3F8FF),
                child: imageUrl != null
                    ? Image.network(
                        imageUrl,
                        headers: ApiConfig.imageHeaders,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return const ImageShimmerBox();
                        },
                        errorBuilder: (context, error, stackTrace) => Icon(
                          Icons.medication_liquid,
                          size: 96,
                          color: colorScheme.primary.withValues(alpha: 0.45),
                        ),
                      )
                    : Icon(
                        Icons.medication_liquid,
                        size: 96,
                        color: colorScheme.primary.withValues(alpha: 0.45),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    obat.nama,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Rp ${formatRupiah(obat.harga)}',
                    style: TextStyle(
                      fontSize: 22,
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Info Chips (Kategori, Jenis Obat, Stok)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (obat.kategoriNama != null &&
                          obat.kategoriNama!.isNotEmpty)
                        _InfoChip(
                          icon: Icons.category_outlined,
                          label: obat.kategoriNama!,
                          bgColor: isDark
                              ? colorScheme.primary.withValues(alpha: 0.2)
                              : const Color(0xFFE3F2FD),
                          fgColor: isDark
                              ? const Color(0xFF90CAF9)
                              : AppColors.primary,
                          borderColor:
                              colorScheme.primary.withValues(alpha: 0.28),
                        ),
                      if (obat.isObatKeras)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF3A1818)
                                : const Color(0xFFFFEBEE),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.red.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 18,
                                height: 18,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.red.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: const Text(
                                  'K',
                                  style: TextStyle(
                                    color: Colors.red,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Obat Keras • Wajib Resep',
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.red.shade300
                                      : Colors.red.shade700,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        _InfoChip(
                          icon: Icons.verified_outlined,
                          label: 'Obat Bebas',
                          bgColor: isDark
                              ? const Color(0xFF10303B)
                              : const Color(0xFFE0F7FA),
                          fgColor: isDark
                              ? Colors.cyan.shade200
                              : const Color(0xFF00796B),
                          borderColor: const Color(0xFF00838F)
                              .withValues(alpha: 0.28),
                        ),
                      _InfoChip(
                        icon: obat.isAvailable
                            ? Icons.inventory_2_outlined
                            : Icons.remove_circle_outline,
                        label: obat.isAvailable
                            ? 'Stok: ${obat.stokTotal}'
                            : 'Stok Habis',
                        bgColor: obat.isAvailable
                            ? (isDark
                                ? AppColors.success.withValues(alpha: 0.18)
                                : const Color(0xFFE8F5E9))
                            : (isDark
                                ? AppColors.danger.withValues(alpha: 0.2)
                                : const Color(0xFFFFEBEE)),
                        fgColor: obat.isAvailable
                            ? (isDark
                                ? Colors.green.shade300
                                : Colors.green.shade800)
                            : (isDark
                                ? Colors.red.shade300
                                : Colors.red.shade700),
                        borderColor: (obat.isAvailable
                                ? AppColors.success
                                : AppColors.danger)
                            .withValues(alpha: 0.3),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),
                  const Text(
                    'Deskripsi Obat',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    obat.deskripsi ?? 'Tidak ada deskripsi obat.',
                    style: TextStyle(
                      color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                      height: 1.55,
                    ),
                  ),

                  if (obat.isObatKeras) ...[
                    const SizedBox(height: 20),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF3A1818)
                            : const Color(0xFFFFF5F5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.red.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: isDark ? Colors.red.shade300 : Colors.red,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Perlu Resep Dokter',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5,
                                    color: isDark
                                        ? Colors.red.shade300
                                        : Colors.red.shade700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Ini adalah obat keras. Anda wajib melampirkan resep dokter yang tervalidasi apoteker untuk melakukan pembelian.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.45,
                                    color: isDark
                                        ? Colors.red.shade100
                                        : Colors.grey.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
              blurRadius: 12,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: obat.isObatKeras
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Subtotal',
                              style: TextStyle(fontSize: 11.5, color: Colors.grey),
                            ),
                            Text(
                              'Rp ${formatRupiah(subtotal)}',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        _QuantityStepper(
                          quantity: _quantity,
                          enabled: obat.isAvailable,
                          canDecrement: _quantity > 1,
                          canIncrement: _quantity < _maxQuantity,
                          onDecrement: _decrement,
                          onIncrement: _increment,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              onPressed:
                                  obat.isAvailable ? _addToCartLocked : null,
                              icon: const Icon(Icons.lock_outline, size: 17),
                              label: const Text(
                                'Tambah Keranjang',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed:
                                  obat.isAvailable ? _openUploadResep : null,
                              icon: const Icon(Icons.document_scanner, size: 17),
                              label: const Text(
                                'Upload Resep',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        _QuantityStepper(
                          quantity: _quantity,
                          enabled: obat.isAvailable,
                          canDecrement: _quantity > 1,
                          canIncrement: _quantity < _maxQuantity,
                          onDecrement: _decrement,
                          onIncrement: _increment,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed:
                                  obat.isAvailable ? _addToCartRegular : null,
                              icon: const Icon(
                                Icons.shopping_cart_outlined,
                                size: 19,
                              ),
                              label: Text(
                                obat.isAvailable
                                    ? 'Tambah • Rp ${formatRupiah(subtotal)}'
                                    : 'Stok Habis',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: colorScheme.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.fgColor,
    required this.borderColor,
  });

  final IconData icon;
  final String label;
  final Color bgColor;
  final Color fgColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fgColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: fgColor,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({
    required this.quantity,
    required this.enabled,
    required this.canDecrement,
    required this.canIncrement,
    required this.onDecrement,
    required this.onIncrement,
  });

  final int quantity;
  final bool enabled;
  final bool canDecrement;
  final bool canIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF252A33)
            : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            tooltip: 'Kurangi jumlah',
            onPressed: (enabled && canDecrement) ? onDecrement : null,
            icon: Icon(
              Icons.remove_rounded,
              size: 18,
              color: (enabled && canDecrement)
                  ? colorScheme.primary
                  : Colors.grey,
            ),
          ),
          SizedBox(
            width: 30,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            tooltip: 'Tambah jumlah',
            onPressed: (enabled && canIncrement) ? onIncrement : null,
            icon: Icon(
              Icons.add_rounded,
              size: 18,
              color: (enabled && canIncrement)
                  ? colorScheme.primary
                  : Colors.grey,
            ),
          ),
        ],
      ),
    );
  }
}
