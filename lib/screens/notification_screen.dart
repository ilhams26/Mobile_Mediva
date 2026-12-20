import 'package:material_ui/material_ui.dart';

import '../models/notification_item.dart';
import '../services/api_service.dart';
import '../widgets/shimmer_skeleton.dart';
import 'cart_screen.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key, this.onOpenCart});

  /// Callback opsional ketika dibuka dari `MainScreen` agar bisa langsung
  /// berpindah ke tab Keranjang sambil membawa referensi obat & resep.
  final void Function({int? targetObatId, int? targetResepId})? onOpenCart;

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  List<NotificationItem> notifications = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchNotifications();
  }

  Future<void> _fetchNotifications() async {
    setState(() => isLoading = true);
    final data = await ApiService.getNotifications();
    if (!mounted) return;
    setState(() {
      notifications = data;
      isLoading = false;
    });
  }

  Future<void> _markAsRead(NotificationItem notif) async {
    if (notif.isRead) return;
    final sukses = await ApiService.markNotificationAsRead(notif.id.toString());
    if (!mounted) return;
    if (sukses) {
      setState(() {
        notifications = notifications
            .map(
              (item) => item.id == notif.id
                  ? NotificationItem(
                      id: item.id,
                      title: item.title,
                      message: item.message,
                      tipe: item.tipe,
                      referenceId: item.referenceId,
                      resepId: item.resepId,
                      obatId: item.obatId,
                      obatNama: item.obatNama,
                      isRead: true,
                      createdAt: item.createdAt,
                    )
                  : item,
            )
            .toList();
      });
    }
  }

  void _navigateToCart({int? targetObatId, int? targetResepId}) {
    if (!mounted) return;
    if (widget.onOpenCart != null) {
      Navigator.pop(context);
      widget.onOpenCart!(
        targetObatId: targetObatId,
        targetResepId: targetResepId,
      );
      return;
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => CartScreen(
          showBackButton: true,
          targetObatId: targetObatId,
          targetResepId: targetResepId,
        ),
      ),
    );
  }

  Future<void> _handleNotificationTap(NotificationItem notif) async {
    await _markAsRead(notif);
    if (!mounted) return;

    // Notifikasi persetujuan resep -> langsung arahkan ke Keranjang agar
    // status resep diverifikasi ulang ke Backend dan produk terkait dibuka.
    if (notif.isPrescriptionApproved) {
      _navigateToCart(
        targetObatId: notif.obatId,
        targetResepId: notif.targetResepId,
      );
      return;
    }

    // Notifikasi penolakan resep -> tampilkan dialog dengan opsi buka keranjang untuk unggah ulang
    if (notif.tipe == 'resep_ditolak') {
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(notif.title),
          content: Text(notif.message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text("Tutup"),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _navigateToCart(
                  targetObatId: notif.obatId,
                  targetResepId: notif.targetResepId,
                );
              },
              child: const Text("Buka Keranjang"),
            ),
          ],
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(notif.title),
        content: Text(notif.message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("Tutup"),
          ),
        ],
      ),
    );
  }

  IconData _iconForNotification(NotificationItem notif) {
    if (notif.isPrescriptionApproved) {
      return Icons.verified_outlined;
    }
    if (notif.tipe == 'resep_ditolak') {
      return Icons.error_outline;
    }
    return Icons.notifications;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Notifikasi",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: isLoading
          ? const NotificationListSkeleton()
          : notifications.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.notifications_off_outlined,
                        size: 80,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 15),
                      const Text(
                        "Belum ada notifikasi",
                        style: TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _fetchNotifications,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: notifications.length,
                    itemBuilder: (context, index) {
                      final notif = notifications[index];
                      final isApproved = notif.isPrescriptionApproved;

                      return Card(
                        elevation: notif.isRead ? 0 : 2,
                        color: notif.isRead
                            ? colorScheme.surface
                            : colorScheme.primary.withValues(alpha: 0.05),
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: notif.isRead
                                ? Colors.transparent
                                : (isApproved
                                    ? Colors.green.withValues(alpha: 0.5)
                                    : colorScheme.primary
                                        .withValues(alpha: 0.5)),
                          ),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: isApproved
                                ? Colors.green.withValues(alpha: 0.16)
                                : (notif.isRead
                                    ? Colors.grey.shade300
                                    : colorScheme.primary
                                        .withValues(alpha: 0.2)),
                            child: Icon(
                              _iconForNotification(notif),
                              color: isApproved
                                  ? Colors.green.shade700
                                  : (notif.isRead
                                      ? Colors.grey
                                      : colorScheme.primary),
                            ),
                          ),
                          title: Text(
                            notif.title,
                            style: TextStyle(
                              fontWeight: notif.isRead
                                  ? FontWeight.normal
                                  : FontWeight.bold,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  notif.message,
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.grey.shade400
                                        : Colors.black54,
                                  ),
                                ),
                                if (isApproved) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    "Ketuk untuk membuka keranjang & verifikasi resep",
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.green.shade700,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          onTap: () => _handleNotificationTap(notif),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
