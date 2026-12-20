/// Model notifikasi dari API `/notifications`.
class NotificationItem {
  final int id;
  final String title;
  final String message;
  final String? tipe;
  final int? referenceId;
  final int? resepId;
  final int? obatId;
  final String? obatNama;
  final bool isRead;
  final String? createdAt;

  const NotificationItem({
    required this.id,
    required this.title,
    required this.message,
    this.tipe,
    this.referenceId,
    this.resepId,
    this.obatId,
    this.obatNama,
    required this.isRead,
    this.createdAt,
  });

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    final tipe = json['tipe']?.toString();
    final refId = json['reference_id'] != null
        ? int.tryParse(json['reference_id'].toString())
        : null;
    final parsedResepId = json['resep_id'] != null
        ? int.tryParse(json['resep_id'].toString())
        : ((tipe == 'resep_disetujui' || tipe == 'resep_ditolak')
            ? refId
            : null);

    return NotificationItem(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      title: json['title']?.toString() ?? 'Pemberitahuan',
      message: json['message']?.toString() ?? '',
      tipe: tipe,
      referenceId: refId,
      resepId: parsedResepId,
      obatId: json['obat_id'] != null
          ? int.tryParse(json['obat_id'].toString())
          : null,
      obatNama: json['obat_nama']?.toString(),
      isRead: json['is_read'] == 1 || json['is_read'] == true,
      createdAt: json['created_at']?.toString(),
    );
  }

  /// Apakah notifikasi ini terkait persetujuan resep.
  bool get isPrescriptionApproved {
    if (tipe == 'resep_disetujui') return true;
    if (tipe == 'resep_ditolak') return false;

    final lowerTitle = title.toLowerCase();
    final lowerMessage = message.toLowerCase();
    if (lowerTitle.contains('ditolak') || lowerMessage.contains('ditolak')) {
      return false;
    }
    return lowerTitle.contains('disetujui') ||
        lowerTitle.contains('valid') ||
        lowerTitle.contains('acc') ||
        (tipe == 'resep' && lowerMessage.contains('disetujui'));
  }

  /// ID resep yang terkait dengan notifikasi ini (jika ada).
  int? get targetResepId => resepId ?? referenceId;
}
