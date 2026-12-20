import '../config/api_config.dart';

/// Model data resep pembeli dari API `/resep`.
class ResepItem {
  final int id;
  final int? obatId;
  final String? obatNama;
  final String status;
  final String? fotoResep;
  final int? orderId;
  final String? orderCode;
  final String? orderStatus;
  final bool isUsed;
  final String? catatan;
  final String? validatedAt;
  final String? createdAt;

  const ResepItem({
    required this.id,
    this.obatId,
    this.obatNama,
    required this.status,
    this.fotoResep,
    this.orderId,
    this.orderCode,
    this.orderStatus,
    this.isUsed = false,
    this.catatan,
    this.validatedAt,
    this.createdAt,
  });

  bool get isApproved => status == 'disetujui';
  bool get isPending => status == 'menunggu_validasi';
  bool get isRejected => status == 'ditolak';

  /// Apakah resep sudah dipakai pada pesanan aktif (belum dibatalkan).
  bool get isUsedInActiveOrder =>
      isUsed || (orderId != null && orderStatus != 'dibatalkan');

  /// Apakah resep ini siap dipakai untuk membuka & checkout obat keras terkait.
  bool get isUsableForCheckout =>
      isApproved && obatId != null && !isUsedInActiveOrder;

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

  factory ResepItem.fromJson(Map<String, dynamic> json) {
    final orderMap = json['order'] is Map<String, dynamic>
        ? json['order'] as Map<String, dynamic>
        : null;
    final obatMap = json['obat'] is Map<String, dynamic>
        ? json['obat'] as Map<String, dynamic>
        : null;

    final int? parsedOrderId = orderMap?['id'] != null
        ? int.tryParse(orderMap!['id'].toString())
        : (json['order_id'] != null
            ? int.tryParse(json['order_id'].toString())
            : null);
    final String? parsedOrderStatus = orderMap?['status']?.toString();
    final int? parsedObatId = json['obat_id'] != null
        ? int.tryParse(json['obat_id'].toString())
        : (obatMap?['id'] != null
            ? int.tryParse(obatMap!['id'].toString())
            : null);

    return ResepItem(
      id: json['id'] is int ? json['id'] as int : int.parse(json['id'].toString()),
      obatId: parsedObatId,
      obatNama: obatMap?['nama']?.toString(),
      status: json['status']?.toString() ?? 'menunggu_validasi',
      fotoResep: ApiConfig.resolveImageUrl(json['foto_resep']?.toString()),
      orderId: parsedOrderId,
      orderCode: orderMap?['order_code']?.toString(),
      orderStatus: parsedOrderStatus,
      isUsed: json['is_used'] == true ||
          json['is_used'] == 1 ||
          (parsedOrderId != null && parsedOrderStatus != 'dibatalkan'),
      catatan: json['catatan']?.toString() ??
          json['alasan_penolakan']?.toString() ??
          json['keterangan']?.toString(),
      validatedAt: json['validated_at']?.toString(),
      createdAt: json['created_at']?.toString(),
    );
  }
}
