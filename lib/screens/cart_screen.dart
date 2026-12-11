import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/cart_item.dart';
import '../models/resep_item.dart';
import '../services/api_service.dart';
import '../services/cart_service.dart';
import '../services/order_service.dart';
import '../utils/confirm_dialog.dart';
import '../utils/currency_formatter.dart';
import '../widgets/shimmer_skeleton.dart';
import 'upload_resep_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key, this.showBackButton = true});

  final bool showBackButton;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  List<CartItem> cartItems = [];
  bool isLoading = true;
  final Map<int, TextEditingController> _qtyControllers = {};
  final Map<int, FocusNode> _qtyFocusNodes = {};

  @override
  void initState() {
    super.initState();
    _loadCart();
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

  Future<void> _loadCart() async {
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
    setState(() {
      cartItems = items;
      isLoading = false;
    });
  }

  void _updateCartData() {
    CartService.saveCart(cartItems);
    setState(() {});
  }

  double get totalHarga {
    double total = 0;
    for (var item in cartItems) {
      if (item.selected) {
        total += item.subtotal;
      }
    }
    return total;
  }

  Future<void> _openCheckoutSheet(List<CartItem> selectedItems) async {
    final needsPrescription = selectedItems.any((item) => item.isObatKeras);
    String selectedMethod = 'midtrans';
    int? selectedResepId;
    List<ResepItem> reseps = [];
    bool loadingReseps = needsPrescription;
    bool isSubmitting = false;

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
            Future<void> loadReseps({int? preferId}) async {
              setModalState(() => loadingReseps = true);
              final list = await ApiService.getReseps();
              if (!modalContext.mounted) return;

              int? nextSelected = preferId ?? selectedResepId;
              if (nextSelected == null) {
                final approved = list.where((r) => r.isApproved).toList();
                if (approved.isNotEmpty) {
                  nextSelected = approved.first.id;
                } else if (list.isNotEmpty) {
                  nextSelected = list.first.id;
                }
              }

              setModalState(() {
                reseps = list;
                selectedResepId = nextSelected;
                loadingReseps = false;
              });
            }

            if (needsPrescription && !initialized) {
              initialized = true;
              Future.microtask(loadReseps);
            }

            final selectedResepList =
                reseps.where((r) => r.id == selectedResepId).toList();
            final ResepItem? selectedResep =
                selectedResepList.isNotEmpty ? selectedResepList.first : null;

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
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Pengambilan langsung di Apotek Mediva (tanpa pengiriman)",
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 14),
                    RadioListTile<String>(
                      value: 'midtrans',
                      groupValue: selectedMethod,
                      contentPadding: EdgeInsets.zero,
                      title: const Text("Pembayaran Online"),
                      onChanged: isSubmitting
                          ? null
                          : (val) => setModalState(() => selectedMethod = val!),
                    ),
                    RadioListTile<String>(
                      value: 'cash',
                      groupValue: selectedMethod,
                      contentPadding: EdgeInsets.zero,
                      title: const Text("Tunai di Apotek"),
                      onChanged: isSubmitting
                          ? null
                          : (val) => setModalState(() => selectedMethod = val!),
                    ),
                    if (needsPrescription) ...[
                      const Divider(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "Resep Dokter (Wajib Obat Keras)",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          TextButton.icon(
                            onPressed: isSubmitting
                                ? null
                                : () async {
                                    final newResepId =
                                        await Navigator.push<int?>(
                                      modalContext,
                                      MaterialPageRoute(
                                        builder: (_) => const UploadResepScreen(
                                          returnResepId: true,
                                        ),
                                      ),
                                    );
                                    if (modalContext.mounted) {
                                      await loadReseps(preferId: newResepId);
                                    }
                                  },
                            icon: const Icon(Icons.upload_file, size: 18),
                            label: const Text("Upload Resep"),
                          ),
                        ],
                      ),
                      if (loadingReseps)
                        const DropdownFieldSkeleton()
                      else if (reseps.isEmpty)
                        const Text(
                          "Belum ada resep terunggah. Silakan upload resep terlebih dahulu.",
                          style: TextStyle(color: Colors.red, fontSize: 12),
                        )
                      else ...[
                        DropdownButtonFormField<int>(
                          initialValue: selectedResepId,
                          decoration: const InputDecoration(
                            labelText: 'Pilih Resep',
                          ),
                          items: reseps
                              .map(
                                (r) => DropdownMenuItem<int>(
                                  value: r.id,
                                  child: Text("Resep #${r.id} (${r.statusLabel})"),
                                ),
                              )
                              .toList(),
                          onChanged: isSubmitting
                              ? null
                              : (val) =>
                                  setModalState(() => selectedResepId = val),
                        ),
                        if (selectedResep != null && !selectedResep.isApproved)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              "Catatan: Resep berstatus '${selectedResep.statusLabel}'. Backend mewajibkan status 'Disetujui' oleh staf sebelum order obat keras diproses.",
                              style: const TextStyle(
                                color: Colors.orange,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: isSubmitting ||
                                (needsPrescription && selectedResepId == null)
                            ? null
                            : () async {
                                setModalState(() => isSubmitting = true);
                                final result = await OrderService.checkout(
                                  context,
                                  selectedItems,
                                  metodePembayaran: selectedMethod,
                                  resepId:
                                      needsPrescription ? selectedResepId : null,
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
                                  await _loadCart();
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

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    bool hasSelectedItems = cartItems.any((item) => item.selected);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        title: const Text(
          "Keranjang Saya",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: isLoading
          ? const CartListSkeleton()
          : cartItems.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.remove_shopping_cart,
                    size: 80,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    "Keranjangmu masih kosong",
                    style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: cartItems.length,
              itemBuilder: (context, index) {
                final item = cartItems[index];

                return GestureDetector(
                  onTap: () {
                    item.selected = !item.selected;
                    _updateCartData();
                  },
                  child: Card(
                    color: colorScheme.surface,
                    elevation: item.selected ? 4 : 1,
                    margin: const EdgeInsets.only(bottom: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: item.selected
                            ? colorScheme.primary
                            : colorScheme.outline.withValues(alpha: 0.3),
                        width: item.selected ? 2.0 : 1.0,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.medication,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(width: 15),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.nama,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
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
                                      icon: Icons.delete_outline_rounded,
                                    );
                                    if (!confirmed || !mounted) return;
                                    final removedId = item.id;
                                    cartItems.removeAt(index);
                                    _disposeItemControllers(removedId);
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
                                  textInputAction: TextInputAction.done,
                                  textAlign: TextAlign.center,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(4),
                                  ],
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    filled: true,
                                    fillColor: colorScheme.surfaceContainerHighest
                                        .withValues(alpha: 0.45),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 7,
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide(
                                        color: colorScheme.outline
                                            .withValues(alpha: 0.35),
                                        width: 1.2,
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide(
                                        color: colorScheme.primary,
                                        width: 1.8,
                                      ),
                                    ),
                                  ),
                                  onChanged: (val) =>
                                      _handleQtyChanged(item, val),
                                  onSubmitted: (_) => _commitQtyInput(item),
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
                                    _showStockLimitWarning(item.stokTotal);
                                  }
                                },
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                item.selected
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked,
                                color: item.selected
                                    ? colorScheme.primary
                                    : Colors.grey.shade400,
                                size: 26,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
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
                onPressed: !hasSelectedItems
                    ? null
                    : () async {
                        FocusScope.of(context).unfocus();
                        for (final item in cartItems) {
                          _commitQtyInput(item);
                        }
                        final selectedItems =
                            cartItems.where((i) => i.selected).toList();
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
}
