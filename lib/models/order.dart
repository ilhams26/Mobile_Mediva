import '../config/api_config.dart';

/// Ringkasan detail resep yang tertaut ke pesanan.
class ResepDetail {
  final int id;
  final String status;
  final String? fotoResep;
  final String? validatedAt;

  const ResepDetail({
    required this.id,
    required this.status,
    this.fotoResep,
    this.validatedAt,
  });

  String get statusLabel {
    switch (status) {
      case 'disetujui':
        return 'Disetujui';
      case 'ditolak':
        return 'Ditolak';
      default:
        return 'Menunggu Validasi';
    }
  }

  factory ResepDetail.fromJson(Map<String, dynamic> json) {
    return ResepDetail(
      id: json['id'] is int ? json['id'] as int : int.parse(json['id'].toString()),
      status: json['status']?.toString() ?? 'menunggu_validasi',
      fotoResep: ApiConfig.resolveImageUrl(json['foto_resep']?.toString()),
      validatedAt: json['validated_at']?.toString(),
    );
  }
}

/// Model pesanan dari API `/orders`.
class Order {
  final int id;
  final String orderCode;
  final String orderSource;
  final String status;
  final String paymentStatus;
  final String metodePembayaran;
  final double totalHarga;
  final String? snapToken;
  final int? resepId;
  final ResepDetail? resepDetail;
  final String? createdAt;
  final DateTime? expiresAt;
  final String? reservationStatus;
  final List<OrderItem> items;

  const Order({
    required this.id,
    required this.orderCode,
    this.orderSource = 'mobile',
    required this.status,
    required this.paymentStatus,
    required this.metodePembayaran,
    required this.totalHarga,
    this.snapToken,
    this.resepId,
    this.resepDetail,
    this.createdAt,
    this.expiresAt,
    this.reservationStatus,
    required this.items,
  });

  /// Sisa waktu pembayaran jika pesanan masih menunggu pembayaran.
  Duration? get remainingPaymentTime {
    if (paymentStatus != 'unpaid' ||
        status != 'diproses' ||
        expiresAt == null) {
      return null;
    }
    return expiresAt!.difference(DateTime.now());
  }

  /// Apakah batas waktu pembayaran pesanan sudah kedaluwarsa.
  bool get isPaymentExpired {
    if (reservationStatus == 'expired') return true;
    if (paymentStatus == 'unpaid' &&
        status == 'diproses' &&
        expiresAt != null) {
      return !DateTime.now().isBefore(expiresAt!);
    }
    return false;
  }

  /// Apakah pesanan ini sedang aktif (belum selesai/dibatalkan/kedaluwarsa).
  bool get isActive =>
      (status == 'diproses' || status == 'siap_diambil') && !isPaymentExpired;

  /// Apakah pesanan menunggu pembayaran online dan belum kedaluwarsa.
  bool get isWaitingPayment =>
      paymentStatus == 'unpaid' &&
      metodePembayaran == 'midtrans' &&
      status == 'diproses' &&
      !isPaymentExpired;

  /// Apakah pesanan masih bisa dibatalkan oleh pembeli.
  bool get canBeCancelled => status == 'diproses' && !isPaymentExpired;

  String get statusLabel {
    if (isPaymentExpired && (status == 'diproses' || status == 'dibatalkan')) {
      return 'Kedaluwarsa';
    }
    switch (status) {
      case 'diproses':
        return 'Diproses';
      case 'siap_diambil':
        return 'Siap Diambil';
      case 'selesai':
        return 'Selesai';
      case 'dibatalkan':
        return 'Dibatalkan';
      default:
        return status.toUpperCase();
    }
  }

  String get paymentMethodLabel {
    switch (metodePembayaran) {
      case 'midtrans':
        return 'Pembayaran Online';
      case 'cash':
        return 'Tunai di Apotek';
      default:
        return metodePembayaran.toUpperCase();
    }
  }

  factory Order.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>?) ??
        (json['order_items'] as List<dynamic>?) ??
        [];
    final rawResep = json['resep'];
    final int? parsedResepId = rawResep is int
        ? rawResep
        : (rawResep is Map<String, dynamic>
            ? int.tryParse(rawResep['id']?.toString() ?? '')
            : (rawResep != null ? int.tryParse(rawResep.toString()) : null));
    final resepDetailMap = json['resep_detail'] is Map<String, dynamic>
        ? json['resep_detail'] as Map<String, dynamic>
        : null;

    final status = json['status']?.toString() ?? '';
    final paymentStatus = json['payment_status']?.toString() ?? '';
    final metode = json['metode_pembayaran']?.toString() ?? '';
    final createdAtStr = json['created_at']?.toString();

    DateTime? parsedExpiresAt = json['expires_at'] != null
        ? DateTime.tryParse(json['expires_at'].toString())?.toLocal()
        : null;

    if (parsedExpiresAt == null &&
        status == 'diproses' &&
        paymentStatus == 'unpaid' &&
        createdAtStr != null) {
      final createdDt = DateTime.tryParse(createdAtStr)?.toLocal();
      if (createdDt != null) {
        parsedExpiresAt = createdDt.add(
          metode == 'midtrans'
              ? const Duration(minutes: 15)
              : const Duration(hours: 48),
        );
      }
    }

    return Order(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      orderCode: json['order_code']?.toString() ?? '-',
      orderSource: json['order_source']?.toString() ?? 'mobile',
      status: status,
      paymentStatus: paymentStatus,
      metodePembayaran: metode,
      totalHarga: double.tryParse(json['total_harga'].toString()) ?? 0,
      snapToken: json['snap_token']?.toString(),
      resepId: parsedResepId ??
          (resepDetailMap != null
              ? int.tryParse(resepDetailMap['id']?.toString() ?? '')
              : null),
      resepDetail:
          resepDetailMap != null ? ResepDetail.fromJson(resepDetailMap) : null,
      createdAt: createdAtStr,
      expiresAt: parsedExpiresAt,
      reservationStatus: json['reservation_status']?.toString(),
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(OrderItem.fromJson)
          .toList(),
    );
  }

  /// Teks ringkasan item pesanan, contoh: "2x Paracetamol, 1x Amoxicillin".
  String get itemsSummary {
    if (items.isEmpty) return 'Tidak ada detail obat';
    return items.map((i) => '${i.qty}x ${i.namaObat}').join(', ');
  }
}

/// Model item di dalam pesanan.
class OrderItem {
  final int id;
  final int? obatId;
  final int qty;
  final double harga;
  final double subtotal;
  final String namaObat;
  final String jenisObat;

  const OrderItem({
    required this.id,
    this.obatId,
    required this.qty,
    required this.harga,
    required this.subtotal,
    required this.namaObat,
    this.jenisObat = 'biasa',
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    final obat = json['obat'] as Map<String, dynamic>? ?? {};
    return OrderItem(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      obatId: obat['id'] != null ? int.tryParse(obat['id'].toString()) : null,
      qty: int.tryParse(json['qty'].toString()) ?? 0,
      harga: double.tryParse(json['harga'].toString()) ?? 0,
      subtotal: double.tryParse(json['subtotal'].toString()) ?? 0,
      namaObat: obat['nama']?.toString() ?? 'Obat',
      jenisObat: obat['jenis']?.toString() ?? 'biasa',
    );
  }
}
