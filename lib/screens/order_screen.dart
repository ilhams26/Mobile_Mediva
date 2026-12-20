import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/order.dart';
import '../services/api_service.dart';
import '../services/order_service.dart';
import '../utils/confirm_dialog.dart';
import '../utils/currency_formatter.dart';
import '../widgets/protected_resep_image.dart';
import '../widgets/shimmer_skeleton.dart';

class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key});

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  bool _isLoading = true;
  bool _isSyncingExpired = false;
  Timer? _countdownTimer;
  List<Order> _activeOrders = [];
  List<Order> _historyOrders = [];

  @override
  void initState() {
    super.initState();
    _fetchOrders();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _syncCountdownTimer() {
    _countdownTimer?.cancel();
    final hasPendingTimer = _activeOrders.any(
      (order) => order.paymentStatus == 'unpaid' && order.expiresAt != null,
    );
    if (!hasPendingTimer) return;

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final hasNewlyExpired = _activeOrders.any((o) => o.isPaymentExpired);
      if (hasNewlyExpired && !_isSyncingExpired) {
        _isSyncingExpired = true;
        _fetchOrders(showSkeleton: false);
      } else {
        setState(() {});
      }
    });
  }

  String _formatOnlineCountdown(Order order) {
    final remaining = order.remainingPaymentTime;
    if (remaining == null) {
      return 'Menunggu Pembayaran Online • Batas waktu 15 menit';
    }
    if (remaining <= Duration.zero) {
      return 'Batas waktu pembayaran habis...';
    }
    final totalSeconds = remaining.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return 'Menunggu Pembayaran Online • Sisa $minutes:$seconds';
  }

  String _formatCashCountdown(Order order) {
    final remaining = order.remainingPaymentTime;
    if (remaining == null) {
      return 'Bayar tunai saat pengambilan di apotek • Batas waktu 48 jam';
    }
    if (remaining <= Duration.zero) {
      return 'Batas waktu pengambilan habis...';
    }
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes.remainder(60);
    return 'Bayar tunai di apotek • Sisa ${hours}j ${minutes}m';
  }

  Future<void> _fetchOrders({bool showSkeleton = true}) async {
    if (showSkeleton) {
      setState(() => _isLoading = true);
    }

    try {
      final allOrders = await ApiService.getOrders();
      if (!mounted) return;

      setState(() {
        _activeOrders = allOrders.where((order) => order.isActive).toList();
        _historyOrders = allOrders.where((order) => !order.isActive).toList();
        _isLoading = false;
        _isSyncingExpired = false;
      });
      _syncCountdownTimer();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isSyncingExpired = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memuat pesanan: $e')),
      );
    }
  }

  Future<void> _handlePayNow(Order order) async {
    final result = await OrderService.payExistingOrder(context, order);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? (result.message ?? 'Pembayaran diproses.')
              : (result.errorMessage ?? 'Gagal membuka pembayaran.'),
        ),
        backgroundColor: result.success ? Colors.green : Colors.red,
      ),
    );
    await _fetchOrders();
  }

  Future<void> _handleCancelOrder(Order order) async {
    final confirmed = await showDestructiveConfirmDialog(
      context,
      title: 'Batalkan Pesanan',
      message:
          'Apakah Anda yakin ingin membatalkan pesanan ${order.orderCode}? Tindakan ini tidak dapat dibatalkan.',
      cancelLabel: 'Tidak',
      confirmLabel: 'Ya, Batalkan',
      icon: Icons.cancel_outlined,
    );

    if (!confirmed || !mounted) return;

    final result = await ApiService.cancelOrder(order.id);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success ? Colors.green : Colors.red,
      ),
    );
    if (result.success) {
      await _fetchOrders();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            "Pesanan Saya",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          bottom: TabBar(
            indicatorColor: colorScheme.primary,
            labelColor: colorScheme.primary,
            unselectedLabelColor: Colors.grey,
            indicatorWeight: 3,
            tabs: const [
              Tab(text: "Sedang Diproses"),
              Tab(text: "Riwayat"),
            ],
          ),
        ),
        body: _isLoading
            ? const TabBarView(
                children: [
                  OrderListSkeleton(),
                  OrderListSkeleton(),
                ],
              )
            : TabBarView(
                children: [
                  _buildOrderList(_activeOrders, isHistory: false),
                  _buildOrderList(_historyOrders, isHistory: true),
                ],
              ),
      ),
    );
  }

  Widget _buildOrderList(List<Order> orders, {required bool isHistory}) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (orders.isEmpty) {
      return Center(
        child: Text(
          isHistory ? "Belum ada riwayat pesanan." : "Tidak ada pesanan aktif.",
          style: TextStyle(color: Colors.grey.shade600),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchOrders,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: orders.length,
        itemBuilder: (context, index) {
          final order = orders[index];

          return Card(
            color: colorScheme.surface,
            elevation: 2,
            margin: const EdgeInsets.only(bottom: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: colorScheme.outline.withValues(alpha: 0.3),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        order.orderCode,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isHistory
                              ? (isDark
                                  ? Colors.grey.shade800
                                  : Colors.grey.shade200)
                              : colorScheme.secondary.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          order.statusLabel,
                          style: TextStyle(
                            color: isHistory
                                ? (isDark
                                    ? Colors.white70
                                    : Colors.grey.shade700)
                                : colorScheme.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Text(
                    order.itemsSummary,
                    style: TextStyle(
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "${order.paymentMethodLabel} • ${order.paymentStatus == 'paid' ? 'Lunas' : 'Belum Bayar'}",
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  if (order.resepDetail != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            "Resep #${order.resepDetail!.id}: ${order.resepDetail!.statusLabel}",
                            style: TextStyle(
                              color: colorScheme.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (order.resepDetail!.fotoResep != null)
                          TextButton.icon(
                            onPressed: () => showProtectedResepPreviewDialog(
                              context,
                              resepId: order.resepDetail!.id,
                              statusLabel: order.resepDetail!.statusLabel,
                              imageUrl: order.resepDetail!.fotoResep,
                            ),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(
                              Icons.receipt_long_outlined,
                              size: 14,
                            ),
                            label: const Text(
                              'Lihat Foto',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Total Belanja",
                        style: TextStyle(color: Colors.grey),
                      ),
                      Text(
                        "Rp ${formatRupiah(order.totalHarga)}",
                        style: TextStyle(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  if (order.isWaitingPayment) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.timer_outlined,
                            size: 16,
                            color: Colors.red,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _formatOnlineCountdown(order),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => _handlePayNow(order),
                        child: const Text("Bayar Sekarang"),
                      ),
                    ),
                  ] else if (order.status != 'dibatalkan' &&
                      !order.isPaymentExpired &&
                      order.paymentStatus == 'unpaid' &&
                      order.metodePembayaran == 'cash') ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.schedule_outlined,
                            size: 16,
                            color: Colors.brown,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _formatCashCountdown(order),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.brown,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (isHistory && order.isPaymentExpired) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.red.shade900.withValues(alpha: 0.35)
                            : Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        "Pesanan dibatalkan otomatis karena melewati batas waktu pembayaran",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: isDark ? Colors.red.shade200 : Colors.red.shade700,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                  if (order.canBeCancelled) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                        ),
                        onPressed: () => _handleCancelOrder(order),
                        child: const Text("Batalkan Pesanan"),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
