import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/user_profile.dart';
import '../services/api_service.dart';
import '../utils/confirm_dialog.dart';
import '../widgets/shimmer_skeleton.dart';
import '../widgets/user_avatar_widget.dart';
import 'account_security_screen.dart';
import 'edit_profile_screen.dart';
import 'login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  UserProfile? userData;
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
    final data = await ApiService.getProfile();
    if (!mounted) return;
    setState(() {
      userData = data;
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
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Aplikasi Apotek Digital berbasis Mobile untuk memudahkan transaksi kesehatan Anda.",
              style: TextStyle(fontStyle: FontStyle.italic),
            ),
            const SizedBox(height: 20),
            const Text(
              "Dikembangkan Oleh:",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 5),
            const Text("1. M. Ilham Ghazali Simarmata"),
            const Text("2. Tsaabita Parisya Mauladi Aziz"),
            const Text("3. Ai Siti Nur Paojiah"),
            const SizedBox(height: 15),
            const Text(
              "Mitra Resmi:",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 5),
            const Text("Apotek Mediva"),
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
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      color: colorScheme.surface,
                      child: Column(
                        children: [
                          UserAvatarWidget(
                            avatarUrl: userData?.avatarUrl,
                            previewBytes: _previewAvatarBytes,
                            radius: 50,
                            showEditBadge: true,
                            isUploading: _isUploadingAvatar,
                            onTap: _handleAvatarAction,
                          ),
                          const SizedBox(height: 15),
                          Text(
                            userData?.username ?? "User",
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            "+62 ${userData?.formattedPhone ?? ''}",
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // --- BAGIAN AKUN: EDIT PROFIL & KEAMANAN AKUN (TERPISAH) ---
                    Container(
                      color: colorScheme.surface,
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
                      color: colorScheme.surface,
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
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }
}
