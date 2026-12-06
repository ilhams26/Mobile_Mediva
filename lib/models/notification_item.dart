/// Model notifikasi dari API `/notifications`.
class NotificationItem {
  final int id;
  final String title;
  final String message;
  final String? tipe;
  final int? referenceId;
  final bool isRead;
  final String? createdAt;

  const NotificationItem({
    required this.id,
    required this.title,
    required this.message,
    this.tipe,
    this.referenceId,
    required this.isRead,
    this.createdAt,
  });

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    return NotificationItem(
      id: json['id'] is int ? json['id'] : int.parse(json['id'].toString()),
      title: json['title']?.toString() ?? 'Pemberitahuan',
      message: json['message']?.toString() ?? '',
      tipe: json['tipe']?.toString(),
      referenceId: json['reference_id'] != null
          ? int.tryParse(json['reference_id'].toString())
          : null,
      isRead: json['is_read'] == 1 || json['is_read'] == true,
      createdAt: json['created_at']?.toString(),
    );
  }

  /// Apakah notifikasi ini terkait persetujuan resep.
  bool get isPrescriptionApproved {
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
}
