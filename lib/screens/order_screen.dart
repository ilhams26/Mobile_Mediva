import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../config/app_theme.dart';
import '../models/order.dart';
import '../services/api_service.dart';
import '../services/order_service.dart';
import '../utils/confirm_dialog.dart';
import '../utils/currency_formatter.dart';
import '../widgets/mediva_empty_state.dart';
import '../widgets/protected_resep_image.dart';
import '../widgets/shimmer_skeleton.dart';

class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key, this.onExploreMedicines});

  final VoidCallback? onExploreMedicines;

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  static const int _midtransTotalSeconds = 15 * 60;
  static const int _cashTotalSeconds = 48 * 60 * 60;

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
      return 'Batas 15 menit';
    }
    if (remaining <= Duration.zero) {
      return 'Waktu habis';
    }
    final totalSeconds = remaining.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String _formatCashCountdown(Order order) {
    final remaining = order.remainingPaymentTime;
    if (remaining == null) {
      return 'Batas 48 jam';
    }
    if (remaining <= Duration.zero) {
      return 'Waktu habis';
    }
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = remaining.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '${hours}j ${minutes}m ${seconds}d';
  }

  double _countdownFraction(Order order, int totalSeconds) {
    final remaining = order.remainingPaymentTime;
    if (remaining == null) return 1.0;
    if (remaining <= Duration.zero) return 0.0;
    return (remaining.inSeconds / totalSeconds).clamp(0.0, 1.0);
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
      return MedivaEmptyState(
        title: isHistory
            ? 'Belum Ada Riwayat Pesanan'
            : 'Belum Ada Pesanan Aktif',
        subtitle: isHistory
            ? 'Riwayat transaksi selesai atau dibatalkan akan tersimpan di sini.'
            : 'Pesanan obat yang sedang diproses akan muncul di sini.',
        actionLabel: 'Jelajahi Obat',
        onAction: widget.onExploreMedicines,
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchOrders,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: orders.length,
        itemBuilder: (context, index) {
          final order = orders[index];
          final bool showStepper =
              order.status != 'dibatalkan' && !order.isPaymentExpired;

          return Card(
            color: colorScheme.surface,
            elevation: 2,
            margin: const EdgeInsets.only(bottom: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: colorScheme.outline.withValues(alpha: 0.28),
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
                      Flexible(
                        child: Text(
                          order.orderCode,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: order.status == 'selesai'
                              ? AppColors.success.withValues(alpha: 0.14)
                              : isHistory
                                  ? (isDark
                                      ? Colors.grey.shade800
                                      : Colors.grey.shade200)
                                  : colorScheme.secondary.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          order.statusLabel,
                          style: TextStyle(
                            color: order.status == 'selesai'
                                ? (isDark
                                    ? Colors.green.shade300
                                    : Colors.green.shade700)
                                : isHistory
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
                  if (showStepper) ...[
                    const SizedBox(height: 14),
                    _OrderProgressStepper(order: order),
                  ],
                  const Divider(height: 22),
                  Text(
                    order.itemsSummary,
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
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
                    const SizedBox(height: 12),
                    _CountdownBanner(
                      icon: Icons.timer_outlined,
                      title: 'Menunggu Pembayaran Online (Batas 15 menit)',
                      countdownText: _formatOnlineCountdown(order),
                      fraction:
                          _countdownFraction(order, _midtransTotalSeconds),
                      bgColor: isDark
                          ? Colors.red.shade900.withValues(alpha: 0.35)
                          : Colors.red.shade50,
                      borderColor: isDark
                          ? Colors.red.shade400.withValues(alpha: 0.45)
                          : Colors.red.shade200,
                      accentColor:
                          isDark ? Colors.red.shade300 : Colors.red.shade700,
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
                    const SizedBox(height: 12),
                    _CountdownBanner(
                      icon: Icons.schedule_outlined,
                      title: 'Bayar Tunai di Apotek (Batas 48 jam)',
                      countdownText: _formatCashCountdown(order),
                      fraction: _countdownFraction(order, _cashTotalSeconds),
                      bgColor: isDark
                          ? Colors.amber.shade900.withValues(alpha: 0.28)
                          : Colors.amber.shade50,
                      borderColor: isDark
                          ? Colors.amber.shade400.withValues(alpha: 0.45)
                          : Colors.amber.shade300,
                      accentColor: isDark
                          ? Colors.amber.shade300
                          : Colors.brown.shade700,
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
                          color: isDark
                              ? Colors.red.shade200
                              : Colors.red.shade700,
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

class _OrderProgressStepper extends StatelessWidget {
  const _OrderProgressStepper({required this.order});

  final Order order;

  static const List<String> _labels = [
    'Dipesan',
    'Bayar /\nValidasi',
    'Diproses',
    'Siap\nDiambil',
    'Selesai',
  ];

  int _resolveCurrentStep() {
    if (order.status == 'selesai') return 4;
    if (order.status == 'siap_diambil') return 3;
    if (order.status == 'diproses') {
      if (order.isWaitingPayment ||
          order.resepDetail?.status == 'menunggu_validasi') {
        return 1;
      }
      return 2;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentStep = _resolveCurrentStep();
    final inactiveColor = isDark ? Colors.grey.shade700 : Colors.grey.shade300;
    final activeColor =
        order.status == 'selesai' ? AppColors.success : colorScheme.primary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(_labels.length, (i) {
        final isCompleted = i < currentStep || currentStep == 4;
        final isCurrent = i == currentStep && currentStep != 4;
        final circleColor =
            (isCompleted || isCurrent) ? activeColor : inactiveColor;
        final leftLineColor = i <= currentStep ? activeColor : inactiveColor;
        final rightLineColor = i < currentStep ? activeColor : inactiveColor;

        return Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 2,
                      color: i == 0 ? Colors.transparent : leftLineColor,
                    ),
                  ),
                  Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isCompleted
                          ? activeColor
                          : isCurrent
                              ? colorScheme.surface
                              : inactiveColor,
                      border: Border.all(
                        color: circleColor,
                        width: isCurrent ? 2.5 : 1.5,
                      ),
                    ),
                    child: isCompleted
                        ? const Icon(
                            Icons.check_rounded,
                            size: 12,
                            color: Colors.white,
                          )
                        : isCurrent
                            ? Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: activeColor,
                                ),
                              )
                            : null,
                  ),
                  Expanded(
                    child: Container(
                      height: 2,
                      color: i == _labels.length - 1
                          ? Colors.transparent
                          : rightLineColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                _labels[i],
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                  fontSize: 9.5,
                  height: 1.15,
                  fontWeight:
                      (isCompleted || isCurrent) ? FontWeight.w700 : FontWeight.w500,
                  color: (isCompleted || isCurrent)
                      ? colorScheme.onSurface
                      : Colors.grey,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _CountdownBanner extends StatelessWidget {
  const _CountdownBanner({
    required this.icon,
    required this.title,
    required this.countdownText,
    required this.fraction,
    required this.bgColor,
    required this.borderColor,
    required this.accentColor,
  });

  final IconData icon;
  final String title;
  final String countdownText;
  final double fraction;
  final Color bgColor;
  final Color borderColor;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accentColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  countdownText,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 4.5,
              backgroundColor: accentColor.withValues(alpha: 0.16),
              valueColor: AlwaysStoppedAnimation<Color>(accentColor),
            ),
          ),
        ],
      ),
    );
  }
}
