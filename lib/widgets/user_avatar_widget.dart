import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../config/api_config.dart';
import 'shimmer_skeleton.dart';

/// Hasil pilihan foto avatar dari bottom sheet.
class AvatarPickResult {
  final Uint8List? bytes;
  final String? filename;
  final bool removeAvatar;
  final String? errorMessage;

  const AvatarPickResult({
    this.bytes,
    this.filename,
    this.removeAvatar = false,
    this.errorMessage,
  });

  bool get hasFile => bytes != null && filename != null;
}

/// Widget lingkaran foto profil dengan shimmer loading, badge kamera, dan state upload.
class UserAvatarWidget extends StatelessWidget {
  final String? avatarUrl;
  final Uint8List? previewBytes;
  final double radius;
  final bool showEditBadge;
  final bool isUploading;
  final VoidCallback? onTap;

  const UserAvatarWidget({
    super.key,
    this.avatarUrl,
    this.previewBytes,
    this.radius = 50,
    this.showEditBadge = false,
    this.isUploading = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final diameter = radius * 2;

    Widget fallbackIcon() {
      return Icon(
        Icons.person,
        size: radius * 1.15,
        color: colorScheme.primary,
      );
    }

    Widget avatarContent;
    if (previewBytes != null) {
      avatarContent = Image.memory(
        previewBytes!,
        width: diameter,
        height: diameter,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallbackIcon(),
      );
    } else if (avatarUrl != null && avatarUrl!.isNotEmpty) {
      avatarContent = Image.network(
        avatarUrl!,
        headers: ApiConfig.imageHeaders,
        width: diameter,
        height: diameter,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return ImageShimmerBox(
            width: diameter,
            height: diameter,
            shape: BoxShape.circle,
          );
        },
        errorBuilder: (_, __, ___) => fallbackIcon(),
      );
    } else {
      avatarContent = fallbackIcon();
    }

    return GestureDetector(
      onTap: isUploading ? null : onTap,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: diameter,
            height: diameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colorScheme.secondary.withValues(alpha: 0.18),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: 0.28),
                width: 2,
              ),
            ),
            child: ClipOval(
              child: Center(child: avatarContent),
            ),
          ),
          if (isUploading)
            Container(
              width: diameter,
              height: diameter,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withValues(alpha: 0.45),
              ),
              child: const Center(
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          if (showEditBadge && !isUploading)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: colorScheme.surface, width: 2.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.camera_alt_rounded,
                  size: 17,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Deteksi ekstensi kanonis dari signature biner JPEG/PNG agar kompatibel dengan Android, iOS, & Web.
String? _detectAllowedImageExtension(Uint8List bytes) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return 'jpg';
  }
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'png';
  }
  return null;
}

/// Tampilkan bottom sheet untuk memilih foto profil dari Galeri/Kamera atau menghapus foto.
Future<AvatarPickResult?> showAvatarPickerSheet(
  BuildContext context, {
  required bool hasExistingAvatar,
}) async {
  const maxBytes = 2 * 1024 * 1024; // 2 MB
  final colorScheme = Theme.of(context).colorScheme;

  final action = await showModalBottomSheet<String>(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: colorScheme.onSurface.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Foto Profil',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              ListTile(
                leading: Icon(
                  Icons.photo_library_outlined,
                  color: colorScheme.primary,
                ),
                title: const Text('Pilih dari Galeri'),
                subtitle: const Text('Format JPG, JPEG, atau PNG (maks. 2 MB)'),
                onTap: () => Navigator.pop(sheetContext, 'gallery'),
              ),
              if (!kIsWeb)
                ListTile(
                  leading: Icon(
                    Icons.camera_alt_outlined,
                    color: colorScheme.primary,
                  ),
                  title: const Text('Ambil Foto dari Kamera'),
                  onTap: () => Navigator.pop(sheetContext, 'camera'),
                ),
              if (hasExistingAvatar)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                  ),
                  title: const Text(
                    'Hapus Foto Profil',
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () => Navigator.pop(sheetContext, 'remove'),
                ),
            ],
          ),
        ),
      );
    },
  );

  if (action == null) return null;
  if (action == 'remove') {
    return const AvatarPickResult(removeAvatar: true);
  }

  try {
    final picker = ImagePicker();
    final source =
        action == 'camera' ? ImageSource.camera : ImageSource.gallery;
    final pickedFile = await picker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 1024,
      maxHeight: 1024,
    );

    if (pickedFile == null) return null;

    final bytes = await pickedFile.readAsBytes();
    if (bytes.length > maxBytes) {
      return const AvatarPickResult(
        errorMessage: 'Ukuran foto profil maksimal 2 MB.',
      );
    }

    final ext = _detectAllowedImageExtension(bytes);
    if (ext == null) {
      return const AvatarPickResult(
        errorMessage: 'Format foto profil hanya boleh JPG, JPEG, atau PNG.',
      );
    }

    final filename = 'avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';
    return AvatarPickResult(bytes: bytes, filename: filename);
  } catch (e) {
    debugPrint('Error pick avatar: $e');
    return const AvatarPickResult(
      errorMessage: 'Gagal memilih foto profil.',
    );
  }
}
