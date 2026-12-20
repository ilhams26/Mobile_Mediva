import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/cart_item.dart';
import '../models/resep_item.dart';
import '../services/api_service.dart';
import '../services/cart_service.dart';
import '../services/order_service.dart';
import '../services/prescription_lock_resolver.dart';
import '../utils/confirm_dialog.dart';
import '../utils/currency_formatter.dart';
import '../widgets/protected_resep_image.dart';
import '../widgets/shimmer_skeleton.dart';
import 'upload_resep_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({
    super.key,
    this.showBackButton = true,
    this.targetObatId,
    this.targetResepId,
    this.syncTrigger = 0,
  });

  final bool showBackButton;
  final int? targetObatId;
  final int? targetResepId;
  final int syncTrigger;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  List<CartItem> cartItems = [];
  List<ResepItem> _verifiedReseps = [];
  bool isLoading = true;
  bool _isSyncingReseps = false;
  int? _highlightedObatId;
  String? _statusBannerMessage;
  bool _statusBannerIsSuccess = false;

  final Map<int, TextEditingController> _qtyControllers = {};
  final Map<int, FocusNode> _qtyFocusNodes = {};

  @override
  void initState() {
    super.initState();
    _loadCartAndVerifyReseps(
      targetObatId: widget.targetObatId,
      targetResepId: widget.targetResepId,
    );
  }

  @override
  void didUpdateWidget(covariant CartScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.syncTrigger != widget.syncTrigger ||
        oldWidget.targetObatId != widget.targetObatId ||
        oldWidget.targetResepId != widget.targetResepId) {
      _loadCartAndVerifyReseps(
        targetObatId: widget.targetObatId,
        targetResepId: widget.targetResepId,
      );
    }
  }

  @override
  void dispose() {
    for (final controller in _qtyControllers.values) {
      controller.dispose();
    }
    for (final node in _qtyFocusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(CartItem item) {
    final existing = _qtyControllers[item.id];
    if (existing != null) {
      return existing;
    }
    final controller = TextEditingController(text: '${item.qty}');
    _qtyControllers[item.id] = controller;
    return controller;
  }

  FocusNode _focusNodeFor(CartItem item) {
    final existing = _qtyFocusNodes[item.id];
    if (existing != null) {
      return existing;
    }
    final node = FocusNode();
    node.addListener(() {
      if (!node.hasFocus && mounted) {
        final matchIndex = cartItems.indexWhere((c) => c.id == item.id);
        if (matchIndex != -1) {
          _commitQtyInput(cartItems[matchIndex]);
        }
      }
    });
    _qtyFocusNodes[item.id] = node;
    return node;
  }

  void _syncControllerText(CartItem item) {
    final controller = _controllerFor(item);
    final text = '${item.qty}';
    if (controller.text != text) {
      controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  void _disposeItemControllers(int itemId) {
    _qtyControllers.remove(itemId)?.dispose();
    _qtyFocusNodes.remove(itemId)?.dispose();
  }

  void _showStockLimitWarning(int maxStock) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          maxStock > 0
              ? 'Jumlah melebihi stok tersedia (maksimal $maxStock unit).'
              : 'Stok obat ini sedang habis.',
        ),
        backgroundColor: Colors.orange,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showLockedWarning(CartItem item, CartItemPrescriptionStatus rxStatus) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text('${item.nama}: ${rxStatus.description}'),
        backgroundColor: Colors.orange.shade800,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _handleQtyChanged(CartItem item, String rawValue) {
    final trimmed = rawValue.trim();
    if (trimmed.isEmpty) return;

    final parsed = int.tryParse(trimmed);
    if (parsed == null) return;

    if (parsed <= 0) {
      return;
    }

    if (item.stokTotal <= 0) {
      item.qty = 1;
      _syncControllerText(item);
      _updateCartData();
      _showStockLimitWarning(0);
      return;
    }

    if (parsed > item.stokTotal) {
      item.qty = item.stokTotal;
      _syncControllerText(item);
      _updateCartData();
      _showStockLimitWarning(item.stokTotal);
      return;
    }

    if (item.qty != parsed) {
      item.qty = parsed;
      _updateCartData();
    }
  }

  void _commitQtyInput(CartItem item) {
    final controller = _controllerFor(item);
    final parsed = int.tryParse(controller.text.trim());

    if (parsed == null || parsed < 1) {
      item.qty = item.qty < 1 ? 1 : item.qty;
      _syncControllerText(item);
      _updateCartData();
      return;
    }

    if (item.stokTotal > 0 && parsed > item.stokTotal) {
      item.qty = item.stokTotal;
      _syncControllerText(item);
      _updateCartData();
      _showStockLimitWarning(item.stokTotal);
      return;
    }

    item.qty = parsed;
    _syncControllerText(item);
    _updateCartData();
  }

  /// Muat item keranjang dari SharedPreferences dan verifikasi status resep
  /// obat keras langsung dari Backend (source of truth LOCK/UNLOCK).
  Future<void> _loadCartAndVerifyReseps({
    int? targetObatId,
    int? targetResepId,
  }) async {
    final items = await CartService.getCart();
    if (!mounted) return;

    final activeIds = items.map((e) => e.id).toSet();
    final staleIds =
        _qtyControllers.keys.where((id) => !activeIds.contains(id)).toList();
    for (final id in staleIds) {
      _disposeItemControllers(id);
    }
    for (final item in items) {
      if (item.stokTotal > 0 && item.qty > item.stokTotal) {
        item.qty = item.stokTotal;
      }
      _syncControllerText(item);
    }

    final hasHardMedicine = items.any((item) => item.isObatKeras);
    final shouldVerifyBackend =
        hasHardMedicine || targetResepId != null || targetObatId != null;

    if (!shouldVerifyBackend) {
      setState(() {
        cartItems = items;
        _verifiedReseps = [];
        _highlightedObatId = null;
        _statusBannerMessage = null;
        isLoading = false;
        _isSyncingReseps = false;
      });
      return;
    }

    setState(() {
      cartItems = items;
      isLoading = false;
      _isSyncingReseps = true;
    });

    final List<ResepItem> fetchedReseps = await ApiService.getReseps();
    ResepItem? specificResep;
    if (targetResepId != null) {
      specificResep = await ApiService.getResepById(targetResepId);
    }

    if (!mounted) return;

    // Gabungkan hasil verifikasi detail resep spesifik sebagai prioritas utama
    final List<ResepItem> mergedReseps = [];
    if (specificResep != null) {
      mergedReseps.add(specificResep);
    }
    for (final r in fetchedReseps) {
      if (specificResep == null || r.id != specificResep.id) {
        mergedReseps.add(r);
      }
    }

    final int? effectiveTargetObatId = targetObatId ?? specificResep?.obatId;
    String? bannerMessage;
    bool bannerSuccess = false;
    int? highlightId = effectiveTargetObatId;

    // Sinkronkan status seleksi berdasarkan hasil verifikasi Backend
    for (final item in items) {
      if (!item.isObatKeras) continue;
      final rxStatus = PrescriptionLockResolver.resolve(item, mergedReseps);
      if (rxStatus.isLocked) {
        item.selected = false;
      } else if (rxStatus.isUnlocked) {
        item.resepId = rxStatus.matchedResep?.id;
        if (effectiveTargetObatId != null && item.id == effectiveTargetObatId) {
          item.selected = true;
        }
      }
    }

    // Siapkan banner verifikasi bila dibuka dari notifikasi resep
    if (targetResepId != null) {
      if (specificResep == null) {
        bannerMessage =
            'Resep #$targetResepId tidak ditemukan atau bukan milik akun Anda. Produk tetap terkunci.';
        bannerSuccess = false;
      } else if (specificResep.isRejected) {
        bannerMessage =
            'Resep #$targetResepId berstatus Ditolak. Produk obat keras tetap terkunci.';
        bannerSuccess = false;
      } else if (specificResep.isPending) {
        bannerMessage =
            'Resep #$targetResepId masih menunggu validasi staf. Produk belum dapat di-checkout.';
        bannerSuccess = false;
      } else if (specificResep.isUsedInActiveOrder) {
        bannerMessage =
            'Resep #$targetResepId sudah digunakan pada pesanan lain.';
        bannerSuccess = false;
      } else if (specificResep.isUsableForCheckout) {
        final matchedCartIndex = effectiveTargetObatId != null
            ? items.indexWhere((i) => i.id == effectiveTargetObatId)
            : -1;
        if (matchedCartIndex != -1) {
          final targetItem = items[matchedCartIndex];
          bannerMessage =
              'Resep #${specificResep.id} untuk ${targetItem.nama} telah diverifikasi & disetujui. Produk terbuka dan siap di-checkout.';
          bannerSuccess = true;
          highlightId = targetItem.id;
        } else {
          final obatLabel = specificResep.obatNama ?? 'obat keras terkait';
          bannerMessage =
              'Resep #${specificResep.id} untuk $obatLabel telah disetujui. Tambahkan produk tersebut ke keranjang untuk melanjutkan checkout.';
          bannerSuccess = true;
        }
      }
    }

    await CartService.saveCart(items);
    if (!mounted) return;

    setState(() {
      cartItems = items;
      _verifiedReseps = mergedReseps;
      _highlightedObatId = highlightId;
      _statusBannerMessage = bannerMessage;
      _statusBannerIsSuccess = bannerSuccess;
      _isSyncingReseps = false;
    });
  }

  void _updateCartData() {
    CartService.saveCart(cartItems);
    setState(() {});
  }

  CartItemPrescriptionStatus _statusFor(CartItem item) {
    return PrescriptionLockResolver.resolve(item, _verifiedReseps);
  }

  List<CartItem> get _checkoutEligibleSelectedItems {
    return cartItems
        .where((item) => item.selected && _statusFor(item).canCheckout)
        .toList();
  }

  double get totalHarga {
    double total = 0;
    for (final item in _checkoutEligibleSelectedItems) {
      total += item.subtotal;
    }
    return total;
  }

  Future<void> _uploadResepForItem(CartItem item) async {
    final newResepId = await Navigator.push<int?>(
      context,
      MaterialPageRoute(
        builder: (_) => UploadResepScreen(
          obatId: item.id.toString(),
          namaObat: item.nama,
          returnResepId: true,
        ),
      ),
    );

    if (!mounted) return;
    if (newResepId != null) {
      await CartService.attachResepToItem(item.id, newResepId);
    }
    await _loadCartAndVerifyReseps(targetObatId: item.id);
  }

  Future<void> _openCheckoutSheet(List<CartItem> selectedItems) async {
    final hardItems = selectedItems.where((i) => i.isObatKeras).toList();
    final needsPrescription = hardItems.isNotEmpty;
    String selectedMethod = 'midtrans';
    bool isVerifying = needsPrescription;
    bool isSubmitting = false;
    List<ResepItem> latestReseps = List<ResepItem>.from(_verifiedReseps);
    String? verificationError;

    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        bool initialized = false;

        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            Map<int, ResepItem> resolveVerifiedMap(List<ResepItem> reseps) {
              final map = <int, ResepItem>{};
              for (final item in hardItems) {
                final st = PrescriptionLockResolver.resolve(item, reseps);
                if (st.isUnlocked && st.matchedResep != null) {
                  map[item.id] = st.matchedResep!;
                }
              }
              return map;
            }

            Future<void> verifyLatestFromBackend() async {
              setModalState(() {
                isVerifying = true;
                verificationError = null;
              });
              final fresh = await ApiService.getReseps();
              if (!modalContext.mounted) return;

              final verifiedMap = resolveVerifiedMap(fresh);
              final missingItems = hardItems
                  .where((item) => !verifiedMap.containsKey(item.id))
                  .toList();

              setModalState(() {
                latestReseps = fresh;
                isVerifying = false;
                if (missingItems.isNotEmpty) {
                  verificationError =
                      'Obat keras ${missingItems.first.nama} belum memiliki resep yang disetujui staf dan tersedia.';
                }
              });
            }

            if (needsPrescription && !initialized) {
              initialized = true;
              Future.microtask(verifyLatestFromBackend);
            }

            final verifiedMap = resolveVerifiedMap(latestReseps);
            final allHardVerified =
                !needsPrescription || verifiedMap.length == hardItems.length;
            final verifiedResepIds = verifiedMap.values
                .map((r) => r.id)
                .toSet()
                .toList();

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 20,
                  bottom: MediaQuery.of(modalContext).viewInsets.bottom + 20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Konfirmasi Pembayaran",
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Pengambilan langsung di Apotek Mediva (tanpa pengiriman)",
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 14),
                    RadioGroup<String>(
                      groupValue: selectedMethod,
                      onChanged: (val) {
                        if (isSubmitting || val == null) return;
                        setModalState(() => selectedMethod = val);
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RadioListTile<String>(
                            value: 'midtrans',
                            enabled: !isSubmitting,
                            contentPadding: EdgeInsets.zero,
                            title: const Text("Pembayaran Online"),
                          ),
                          RadioListTile<String>(
                            value: 'cash',
                            enabled: !isSubmitting,
                            contentPadding: EdgeInsets.zero,
                            title: const Text("Tunai di Apotek"),
                          ),
                        ],
                      ),
                    ),
                    if (needsPrescription) ...[
                      const Divider(height: 20),
                      const Text(
                        "Verifikasi Resep Obat Keras",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      if (isVerifying)
                        const DropdownFieldSkeleton()
                      else if (verificationError != null || !allHardVerified)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.red.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            verificationError ??
                                'Sebagian obat keras belum memiliki resep yang disetujui staf.',
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 12,
                            ),
                          ),
                        )
                      else
                        Column(
                          children: hardItems.map((item) {
                            final resep = verifiedMap[item.id]!;
                            return Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.green.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.verified,
                                    color: Colors.green,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      "${item.nama} · Resep #${resep.id} (Disetujui)",
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (resep.fotoResep != null)
                                    TextButton.icon(
                                      onPressed: () =>
                                          showProtectedResepPreviewDialog(
                                        modalContext,
                                        resepId: resep.id,
                                        statusLabel: resep.statusLabel,
                                        imageUrl: resep.fotoResep,
                                      ),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      icon: const Icon(
                                        Icons.receipt_long_outlined,
                                        size: 14,
                                      ),
                                      label: const Text(
                                        'Lihat Foto',
                                        style: TextStyle(fontSize: 11.5),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: isSubmitting ||
                                isVerifying ||
                                !allHardVerified
                            ? null
                            : () async {
                                setModalState(() => isSubmitting = true);
                                final result = await OrderService.checkout(
                                  context,
                                  selectedItems,
                                  metodePembayaran: selectedMethod,
                                  resepId: needsPrescription &&
                                          verifiedResepIds.isNotEmpty
                                      ? verifiedResepIds.first
                                      : null,
                                  resepIds: needsPrescription
                                      ? verifiedResepIds
                                      : null,
                                );

                                if (!modalContext.mounted) return;
                                Navigator.pop(modalContext);

                                if (!mounted) return;
                                if (result.success) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        result.message ??
                                            "Pesanan berhasil dibuat!",
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                  await _loadCartAndVerifyReseps();
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        result.errorMessage ??
                                            "Checkout gagal.",
                                      ),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                  await _loadCartAndVerifyReseps();
                                }
                              },
                        child: isSubmitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                "Buat Pesanan",
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPrescriptionStatusSection(
    CartItem item,
    CartItemPrescriptionStatus rxStatus,
  ) {
    final bool isUnlocked = rxStatus.isUnlocked;
    final bool isPending =
        rxStatus.state == PrescriptionLockState.pendingValidation;
    final bool isRejected = rxStatus.state == PrescriptionLockState.rejected;

    final Color accentColor = isUnlocked
        ? Colors.green.shade700
        : (isRejected ? Colors.red.shade700 : Colors.orange.shade800);
    final IconData statusIcon = isUnlocked
        ? Icons.lock_open
        : (isPending
            ? Icons.hourglass_top_rounded
            : (isRejected ? Icons.gpp_bad_outlined : Icons.lock_outline));

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accentColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(statusIcon, size: 16, color: accentColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  rxStatus.badgeLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: accentColor,
                  ),
                ),
              ),
              if (rxStatus.isLocked && !isPending)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => _uploadResepForItem(item),
                  icon: const Icon(Icons.upload_file, size: 15),
                  label: Text(
                    isRejected ? 'Upload Ulang' : 'Upload Resep',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              if (isPending)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: _isSyncingReseps
                      ? null
                      : () => _loadCartAndVerifyReseps(targetObatId: item.id),
                  icon: const Icon(Icons.refresh, size: 15),
                  label: const Text(
                    'Cek Status',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            rxStatus.description,
            style: TextStyle(
              fontSize: 11.5,
              color: Colors.grey.shade700,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final selectedEligible = _checkoutEligibleSelectedItems;
    final bool hasSelectedItems = selectedEligible.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        title: const Text(
          "Keranjang Saya",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          if (cartItems.any((item) => item.isObatKeras))
            IconButton(
              tooltip: 'Sinkronkan status resep',
              onPressed: _isSyncingReseps
                  ? null
                  : () => _loadCartAndVerifyReseps(),
              icon: _isSyncingReseps
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
            ),
        ],
      ),
      body: isLoading
          ? const CartListSkeleton()
          : cartItems.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_statusBannerMessage != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          child: _buildTopVerificationBanner(),
                        ),
                      Icon(
                        Icons.remove_shopping_cart,
                        size: 80,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "Keranjangmu masih kosong",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => _loadCartAndVerifyReseps(),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: cartItems.length +
                        (_statusBannerMessage != null ? 1 : 0),
                    itemBuilder: (context, rawIndex) {
                      if (_statusBannerMessage != null && rawIndex == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _buildTopVerificationBanner(),
                        );
                      }
                      final index = _statusBannerMessage != null
                          ? rawIndex - 1
                          : rawIndex;
                      final item = cartItems[index];
                      final rxStatus = _statusFor(item);
                      final bool isLocked = rxStatus.isLocked;
                      final bool isHighlighted = _highlightedObatId != null &&
                          _highlightedObatId == item.id;

                      return GestureDetector(
                        onTap: () {
                          if (isLocked) {
                            _showLockedWarning(item, rxStatus);
                            return;
                          }
                          item.selected = !item.selected;
                          _updateCartData();
                        },
                        child: Card(
                          color: colorScheme.surface,
                          elevation: (item.selected || isHighlighted) ? 4 : 1,
                          margin: const EdgeInsets.only(bottom: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: isHighlighted && rxStatus.isUnlocked
                                  ? Colors.green
                                  : (isLocked
                                      ? Colors.orange.withValues(alpha: 0.6)
                                      : (item.selected
                                          ? colorScheme.primary
                                          : colorScheme.outline
                                              .withValues(alpha: 0.3))),
                              width: (item.selected || isHighlighted)
                                  ? 2.0
                                  : 1.0,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Container(
                                          width: 60,
                                          height: 60,
                                          decoration: BoxDecoration(
                                            color: colorScheme
                                                .surfaceContainerHighest,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Icon(
                                            Icons.medication,
                                            color: isLocked
                                                ? Colors.orange.shade700
                                                : Colors.grey,
                                          ),
                                        ),
                                        if (item.isObatKeras)
                                          Positioned(
                                            right: -4,
                                            top: -4,
                                            child: Container(
                                              padding: const EdgeInsets.all(4),
                                              decoration: BoxDecoration(
                                                color: isLocked
                                                    ? Colors.orange.shade800
                                                    : Colors.green.shade700,
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(
                                                isLocked
                                                    ? Icons.lock
                                                    : Icons.lock_open,
                                                size: 12,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(width: 15),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  item.nama,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 16,
                                                  ),
                                                ),
                                              ),
                                              if (item.isObatKeras)
                                                Container(
                                                  margin: const EdgeInsets.only(
                                                    left: 6,
                                                  ),
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.red
                                                        .withValues(alpha: 0.1),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            6),
                                                  ),
                                                  child: const Text(
                                                    'K',
                                                    style: TextStyle(
                                                      color: Colors.red,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            "Rp ${formatRupiah(item.harga)}",
                                            style: TextStyle(
                                              color: colorScheme.primary,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            "Stok: ${item.stokTotal}",
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(
                                            minWidth: 34,
                                            minHeight: 34,
                                          ),
                                          icon: const Icon(
                                            Icons.remove_circle_outline,
                                            color: Colors.redAccent,
                                          ),
                                          onPressed: () async {
                                            if (item.qty > 1) {
                                              item.qty--;
                                              _syncControllerText(item);
                                              _updateCartData();
                                            } else {
                                              final confirmed =
                                                  await showDestructiveConfirmDialog(
                                                context,
                                                title: 'Hapus dari Keranjang',
                                                message:
                                                    'Hapus ${item.nama} dari keranjang belanja Anda?',
                                                cancelLabel: 'Batal',
                                                confirmLabel: 'Ya, Hapus',
                                                icon:
                                                    Icons.delete_outline_rounded,
                                              );
                                              if (!confirmed || !mounted) {
                                                return;
                                              }
                                              final removedId = item.id;
                                              cartItems.removeAt(index);
                                              _disposeItemControllers(
                                                  removedId);
                                              _updateCartData();
                                            }
                                          },
                                        ),
                                        SizedBox(
                                          width: 46,
                                          height: 34,
                                          child: TextField(
                                            controller: _controllerFor(item),
                                            focusNode: _focusNodeFor(item),
                                            keyboardType: TextInputType.number,
                                            textInputAction:
                                                TextInputAction.done,
                                            textAlign: TextAlign.center,
                                            inputFormatters: [
                                              FilteringTextInputFormatter
                                                  .digitsOnly,
                                              LengthLimitingTextInputFormatter(
                                                  4),
                                            ],
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                            ),
                                            decoration: InputDecoration(
                                              isDense: true,
                                              filled: true,
                                              fillColor: colorScheme
                                                  .surfaceContainerHighest
                                                  .withValues(alpha: 0.45),
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 4,
                                                vertical: 7,
                                              ),
                                              enabledBorder: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                borderSide: BorderSide(
                                                  color: colorScheme.outline
                                                      .withValues(alpha: 0.35),
                                                  width: 1.2,
                                                ),
                                              ),
                                              focusedBorder: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                borderSide: BorderSide(
                                                  color: colorScheme.primary,
                                                  width: 1.8,
                                                ),
                                              ),
                                            ),
                                            onChanged: (val) =>
                                                _handleQtyChanged(item, val),
                                            onSubmitted: (_) =>
                                                _commitQtyInput(item),
                                          ),
                                        ),
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(
                                            minWidth: 34,
                                            minHeight: 34,
                                          ),
                                          icon: Icon(
                                            Icons.add_circle_outline,
                                            color: colorScheme.primary,
                                          ),
                                          onPressed: () {
                                            if (item.qty < item.stokTotal) {
                                              item.qty++;
                                              _syncControllerText(item);
                                              _updateCartData();
                                            } else {
                                              _showStockLimitWarning(
                                                  item.stokTotal);
                                            }
                                          },
                                        ),
                                        const SizedBox(width: 4),
                                        isLocked
                                            ? Tooltip(
                                                message: rxStatus.badgeLabel,
                                                child: Icon(
                                                  Icons.lock,
                                                  color: Colors.orange.shade800,
                                                  size: 24,
                                                ),
                                              )
                                            : Icon(
                                                item.selected
                                                    ? Icons.check_circle
                                                    : Icons
                                                        .radio_button_unchecked,
                                                color: item.selected
                                                    ? colorScheme.primary
                                                    : Colors.grey.shade400,
                                                size: 26,
                                              ),
                                      ],
                                    ),
                                  ],
                                ),
                                if (item.isObatKeras)
                                  _buildPrescriptionStatusSection(
                                    item,
                                    rxStatus,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Total Pembayaran",
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  Text(
                    "Rp ${formatRupiah(totalHarga)}",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: colorScheme.primary,
                    ),
                  ),
                ],
              ),
              ElevatedButton(
                onPressed: !hasSelectedItems || _isSyncingReseps
                    ? null
                    : () async {
                        FocusScope.of(context).unfocus();
                        for (final item in cartItems) {
                          _commitQtyInput(item);
                        }
                        final selectedItems = _checkoutEligibleSelectedItems;
                        if (selectedItems.isEmpty) {
                          return;
                        }
                        final invalidStock = selectedItems.where(
                          (i) => i.stokTotal <= 0 || i.qty > i.stokTotal,
                        );
                        if (invalidStock.isNotEmpty) {
                          final first = invalidStock.first;
                          _showStockLimitWarning(first.stokTotal);
                          return;
                        }
                        await _openCheckoutSheet(selectedItems);
                      },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 30,
                    vertical: 12,
                  ),
                ),
                child: const Text(
                  "Checkout",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopVerificationBanner() {
    final Color bannerColor =
        _statusBannerIsSuccess ? Colors.green.shade700 : Colors.orange.shade800;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bannerColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: bannerColor.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            _statusBannerIsSuccess
                ? Icons.check_circle_outline
                : Icons.info_outline,
            color: bannerColor,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _statusBannerMessage!,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: bannerColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
