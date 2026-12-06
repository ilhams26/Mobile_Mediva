import '../config/api_config.dart';

/// Model data resep pembeli dari API `/resep`.
class ResepItem {
  final int id;
  final String status;
  final String? fotoResep;
  final int? orderId;
  final String? orderCode;
  final String? validatedAt;
  final String? createdAt;

  const ResepItem({
    required this.id,
    required this.status,
    this.fotoResep,
    this.orderId,
    this.orderCode,
    this.validatedAt,
    this.createdAt,
  });

  bool get isApproved => status == 'disetujui';
  bool get isPending => status == 'menunggu_validasi';
  bool get isRejected => status == 'ditolak';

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

    return ResepItem(
      id: json['id'] is int ? json['id'] as int : int.parse(json['id'].toString()),
      status: json['status']?.toString() ?? 'menunggu_validasi',
      fotoResep: ApiConfig.resolveImageUrl(json['foto_resep']?.toString()),
      orderId: orderMap?['id'] != null
          ? int.tryParse(orderMap!['id'].toString())
          : (json['order_id'] != null
              ? int.tryParse(json['order_id'].toString())
              : null),
      orderCode: orderMap?['order_code']?.toString(),
      validatedAt: json['validated_at']?.toString(),
      createdAt: json['created_at']?.toString(),
    );
  }
}
