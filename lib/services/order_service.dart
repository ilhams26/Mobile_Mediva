import 'package:material_ui/material_ui.dart';

import '../models/cart_item.dart';
import '../models/order.dart';
import '../screens/midtrans_screen.dart';
import 'api_service.dart';
import 'cart_service.dart';
import 'home_cache_service.dart';

/// Hasil checkout yang dikembalikan ke caller.
class CheckoutResult {
  final bool success;
  final String? message;
  final String? errorMessage;
  final Order? order;

  const CheckoutResult({
    required this.success,
    this.message,
    this.errorMessage,
    this.order,
  });
}

/// Service untuk memproses checkout Mobile Order 2-tahap (Cash & Midtrans).
class OrderService {
  OrderService._();

  /// Proses checkout Mobile Order:
  /// - Tahap 1: Buat order (`POST /api/orders`) untuk metode `midtrans` atau `cash`.
  /// - Tahap 2 (khusus `midtrans`): Inisiasi pembayaran (`POST /api/orders/{id}/pay`)
  ///   lalu buka [MidtransPaymentScreen].
  static Future<CheckoutResult> checkout(
    BuildContext context,
    List<CartItem> selectedItems, {
    required String metodePembayaran,
    int? resepId,
    List<int>? resepIds,
  }) async {
    try {
      final itemsPayload =
          selectedItems.map((item) => item.toCheckoutPayload()).toList();

      final createRes = await ApiService.createOrder(
        items: itemsPayload,
        metodePembayaran: metodePembayaran,
        resepId: resepId,
        resepIds: resepIds,
      );

      if (!createRes.success || createRes.data == null) {
        return CheckoutResult(
          success: false,
          errorMessage: createRes.message,
        );
      }

      final order = Order.fromJson(createRes.data!);
      final boughtIds = selectedItems.map((e) => e.id).toList();
      await CartService.removeItems(boughtIds);
      HomeCacheService.instance.invalidateCatalogAndRecommendations();

      if (metodePembayaran == 'cash') {
        return CheckoutResult(
          success: true,
          order: order,
          message:
              'Pesanan ${order.orderCode} berhasil dibuat! Silakan ambil dan bayar tunai di apotek dalam 48 jam.',
        );
      }

      final payRes = await ApiService.payOrderMidtrans(order.id);
      if (!payRes.success || payRes.data == null) {
        return CheckoutResult(
          success: true,
          order: order,
          message:
              'Pesanan ${order.orderCode} dibuat, namun pembayaran Midtrans belum dapat dibuka (${payRes.message}). Anda dapat membayar ulang dari menu Pesanan.',
        );
      }

      final snapToken = payRes.data!['snap_token']?.toString() ?? '';
      final redirectUrl = payRes.data!['redirect_url']?.toString();

      if (snapToken.isEmpty && (redirectUrl == null || redirectUrl.isEmpty)) {
        return CheckoutResult(
          success: true,
          order: order,
          message:
              'Pesanan ${order.orderCode} berhasil dibuat. Lanjutkan pembayaran melalui menu Pesanan.',
        );
      }

      if (!context.mounted) {
        return CheckoutResult(success: true, order: order);
      }

      final paid = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) => MidtransPaymentScreen(
            snapToken: snapToken,
            redirectUrl: redirectUrl,
            orderCode: order.orderCode,
          ),
        ),
      );

      return CheckoutResult(
        success: true,
        order: order,
        message: paid == true
            ? 'Pembayaran untuk ${order.orderCode} telah diproses.'
            : 'Pesanan ${order.orderCode} menunggu pembayaran online (batas 15 menit).',
      );
    } catch (e) {
      return const CheckoutResult(
        success: false,
        errorMessage: 'Terjadi kesalahan. Cek koneksi Anda.',
      );
    }
  }

  /// Lanjutkan pembayaran Midtrans untuk pesanan yang berstatus `isWaitingPayment`.
  static Future<CheckoutResult> payExistingOrder(
    BuildContext context,
    Order order,
  ) async {
    if (order.isPaymentExpired) {
      return const CheckoutResult(
        success: false,
        errorMessage:
            'Batas waktu pembayaran telah habis. Pesanan otomatis dibatalkan.',
      );
    }

    try {
      final payRes = await ApiService.payOrderMidtrans(order.id);
      if (!payRes.success || payRes.data == null) {
        return CheckoutResult(
          success: false,
          errorMessage: payRes.message,
        );
      }

      final snapToken = payRes.data!['snap_token']?.toString() ?? '';
      final redirectUrl = payRes.data!['redirect_url']?.toString();

      if (snapToken.isEmpty && (redirectUrl == null || redirectUrl.isEmpty)) {
        return const CheckoutResult(
          success: false,
          errorMessage: 'Token pembayaran Midtrans tidak tersedia.',
        );
      }

      if (!context.mounted) {
        return const CheckoutResult(success: false);
      }

      final paid = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (context) => MidtransPaymentScreen(
            snapToken: snapToken,
            redirectUrl: redirectUrl,
            orderCode: order.orderCode,
          ),
        ),
      );

      return CheckoutResult(
        success: true,
        order: order,
        message: paid == true
            ? 'Pembayaran untuk ${order.orderCode} telah diproses.'
            : 'Halaman pembayaran ditutup. Status dapat dicek di menu Pesanan.',
      );
    } catch (e) {
      return const CheckoutResult(
        success: false,
        errorMessage: 'Terjadi kesalahan saat membuka pembayaran Midtrans.',
      );
    }
  }
}
