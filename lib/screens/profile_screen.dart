import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../config/app_theme.dart';
import '../main.dart';
import '../models/order.dart';
import '../models/resep_item.dart';
import '../models/user_profile.dart';
import '../services/api_service.dart';
import '../utils/confirm_dialog.dart';
import '../widgets/shimmer_skeleton.dart';
import '../widgets/user_avatar_widget.dart';
import 'account_security_screen.dart';
import 'edit_profile_screen.dart';
import 'login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.onOpenOrders});

  final VoidCallback? onOpenOrders;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  UserProfile? userData;
  int _activeOrdersCount = 0;
  int _validatedResepsCount = 0;
  bool isLoading = true;
  bool _isUploadingAvatar = false;
  Uint8List? _previewAvatarBytes;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile({bool showSkeleton = true}) async {
    if (showSkeleton) {
      setState(() => isLoading = true);
    }

    final results = await Future.wait<dynamic>([
      ApiService.getProfile().catchError((_) => null),
      ApiService.getOrders().catchError((_) => <Order>[]),
      ApiService.getReseps().catchError((_) => <ResepItem>[]),
    ]);

    if (!mounted) return;
    final profile = results[0] as UserProfile?;
    final orders = results[1] as List<Order>;
    final reseps = results[2] as List<ResepItem>;

    setState(() {
      userData = profile;
      _activeOrdersCount = orders.where((o) => o.isActive).length;
      _validatedResepsCount = reseps.where((r) => r.isApproved).length;
      _previewAvatarBytes = null;
      isLoading = false;
    });
  }

  void _showSnack(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  Future<void> _handleAvatarAction() async {
    if (_isUploadingAvatar) return;

    final pick = await showAvatarPickerSheet(
      context,
      hasExistingAvatar:
          (userData?.avatarUrl != null && userData!.avatarUrl!.isNotEmpty) ||
              _previewAvatarBytes != null,
    );

    if (!mounted || pick == null) return;

    if (pick.errorMessage != null) {
      _showSnack(pick.errorMessage!, Colors.red);
      return;
    }

    if (pick.removeAvatar) {
      final confirmed = await showDestructiveConfirmDialog(
        context,
        title: 'Hapus Foto Profil',
        message: 'Apakah Anda yakin ingin menghapus foto profil saat ini?',
        cancelLabel: 'Batal',
        confirmLabel: 'Ya, Hapus',
        icon: Icons.delete_outline_rounded,
      );
      if (!confirmed || !mounted) return;

      setState(() => _isUploadingAvatar = true);
      final result = await ApiService.deleteAvatar();
      if (!mounted) return;
      setState(() {
        _isUploadingAvatar = false;
        if (result.success && result.data != null) {
          userData = UserProfile.fromJson(result.data!);
          _previewAvatarBytes = null;
        }
      });
      if (result.success && result.data == null) {
        await _loadProfile(showSkeleton: false);
      }
      _showSnack(result.message, result.success ? Colors.green : Colors.red);
      return;
    }

    if (pick.hasFile) {
      setState(() {
        _previewAvatarBytes = pick.bytes;
        _isUploadingAvatar = true;
      });

      final result = await ApiService.uploadAvatar(
        bytes: pick.bytes!,
        filename: pick.filename!,
      );

      if (!mounted) return;
      setState(() {
        _isUploadingAvatar = false;
        if (result.success && result.data != null) {
          userData = UserProfile.fromJson(result.data!);
          _previewAvatarBytes = null;
        } else if (!result.success) {
          _previewAvatarBytes = null;
        }
      });

      if (result.success && result.data == null) {
        await _loadProfile(showSkeleton: false);
      }
      _showSnack(result.message, result.success ? Colors.green : Colors.red);
    }
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Row(
          children: [
            Image.asset('assets/images/Logo_Mediva.png', height: 30),
            const SizedBox(width: 10),
            const Text(
              "Mediva",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Aplikasi Apotek Digital berbasis Mobile untuk memudahkan transaksi kesehatan Anda.",
              style: TextStyle(fontStyle: FontStyle.italic),
            ),
            SizedBox(height: 20),
            Text(
              "Dikembangkan Oleh:",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 5),
            Text("1. M. Ilham Ghazali Simarmata"),
            Text("2. Tsaabita Parisya Mauladi Aziz"),
            Text("3. Ai Siti Nur Paojiah"),
            SizedBox(height: 15),
            Text(
              "Mitra Resmi:",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 5),
            Text("Apotek Mediva"),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              "Tutup",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Profil Saya",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: isLoading
          ? const ProfileSkeleton()
          : RefreshIndicator(
              onRefresh: _loadProfile,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 24),
                child: Column(
                  children: [
                    // Header Gradien Biru Mediva + Ringkasan Pesanan Aktif & Resep Tervalidasi
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.all(16),
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? const [
                                  Color(0xFF0D254C),
                                  Color(0xFF153B75),
                                ]
                              : const [
                                  AppColors.primary,
                                  AppColors.primaryLight,
                                  Color(0xFF29B6F6),
                                ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(
                              alpha: isDark ? 0.35 : 0.24,
                            ),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.85),
                                width: 2.5,
                              ),
                            ),
                            child: UserAvatarWidget(
                              avatarUrl: userData?.avatarUrl,
                              previewBytes: _previewAvatarBytes,
                              radius: 44,
                              showEditBadge: true,
                              isUploading: _isUploadingAvatar,
                              onTap: _handleAvatarAction,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            userData?.username ?? "User",
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "+62 ${userData?.formattedPhone ?? ''}",
                            style: TextStyle(
                              fontSize: 13.5,
                              color: Colors.white.withValues(alpha: 0.86),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: _ProfileStatGlassCard(
                                  icon: Icons.local_shipping_outlined,
                                  value: '$_activeOrdersCount',
                                  label: 'Pesanan Aktif',
                                  onTap: widget.onOpenOrders,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _ProfileStatGlassCard(
                                  icon: Icons.verified_user_outlined,
                                  value: '$_validatedResepsCount',
                                  label: 'Resep Tervalidasi',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // --- BAGIAN AKUN: EDIT PROFIL & KEAMANAN AKUN ---
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: colorScheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: colorScheme.outline.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Column(
                        children: [
                          ListTile(
                            leading: Icon(
                              Icons.edit_outlined,
                              color: colorScheme.primary,
                            ),
                            title: const Text("Edit Profil"),
                            subtitle: const Text(
                              "Ubah data pribadi & foto profil",
                              style: TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(
                              Icons.arrow_forward_ios,
                              size: 16,
                            ),
                            onTap: () async {
                              final result = await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      EditProfileScreen(userData: userData),
                                ),
                              );

                              if (result == true) {
                                _loadProfile(showSkeleton: false);
                              }
                            },
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: Icon(
                              Icons.shield_outlined,
                              color: colorScheme.primary,
                            ),
                            title: const Text("Keamanan Akun"),
                            subtitle: const Text(
                              "Ganti password",
                              style: TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(
                              Icons.arrow_forward_ios,
                              size: 16,
                            ),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const AccountSecurityScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // --- BAGIAN PREFERENSI & LAINNYA ---
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: colorScheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: colorScheme.outline.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Column(
                        children: [
                          ListTile(
                            leading: Icon(
                              Icons.dark_mode_outlined,
                              color: colorScheme.primary,
                            ),
                            title: const Text("Mode Gelap"),
                            trailing: Switch(
                              activeThumbColor: colorScheme.primary,
                              value: themeNotifier.value == ThemeMode.dark,
                              onChanged: (val) => themeNotifier.value = val
                                  ? ThemeMode.dark
                                  : ThemeMode.light,
                            ),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: Icon(
                              Icons.info_outline,
                              color: colorScheme.primary,
                            ),
                            title: const Text("Tentang Aplikasi"),
                            trailing: const Icon(
                              Icons.arrow_forward_ios,
                              size: 16,
                            ),
                            onTap: _showAboutDialog,
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading:
                                const Icon(Icons.logout, color: Colors.red),
                            title: const Text(
                              "Keluar Akun",
                              style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            onTap: () async {
                              final confirmed =
                                  await showDestructiveConfirmDialog(
                                context,
                                title: 'Keluar Akun',
                                message:
                                    'Apakah Anda yakin ingin keluar dari akun Mediva Anda?',
                                cancelLabel: 'Batal',
                                confirmLabel: 'Ya, Keluar',
                                icon: Icons.logout_rounded,
                              );
                              if (!confirmed || !context.mounted) return;

                              await ApiService.logout();
                              if (!context.mounted) return;
                              Navigator.pushAndRemoveUntil(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const LoginScreen(),
                                ),
                                (r) => false,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _ProfileStatGlassCard extends StatelessWidget {
  const _ProfileStatGlassCard({
    required this.icon,
    required this.value,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final String value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: Colors.white),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.1,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.88),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return content;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: content,
      ),
    );
  }
}
