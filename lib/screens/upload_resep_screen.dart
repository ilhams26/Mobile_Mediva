import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../config/app_theme.dart';
import '../models/medicine.dart';
import '../models/resep_item.dart';
import '../services/api_service.dart';
import '../services/cart_service.dart';
import '../utils/web_camera_capture.dart';
import '../widgets/protected_resep_image.dart';
import '../widgets/shimmer_skeleton.dart';

class UploadResepScreen extends StatefulWidget {
  final Medicine? obat;
  final String? obatId;
  final String? namaObat;
  final int? orderId;
  final bool returnResepId;

  const UploadResepScreen({
    super.key,
    this.obat,
    this.obatId,
    this.namaObat,
    this.orderId,
    this.returnResepId = false,
  });

  @override
  State<UploadResepScreen> createState() => _UploadResepScreenState();
}

class _UploadResepScreenState extends State<UploadResepScreen> {
  static const int _maxFileBytes = 2 * 1024 * 1024;

  Uint8List? _imageBytes;
  String? _imageFilename;
  final _picker = ImagePicker();
  bool _isUploading = false;

  List<ResepItem> _resepHistory = [];
  bool _loadingHistory = true;

  @override
  void initState() {
    super.initState();
    _loadResepHistory();
  }

  Future<void> _loadResepHistory() async {
    if (!mounted) return;
    setState(() => _loadingHistory = true);
    try {
      final list = await ApiService.getReseps();
      if (!mounted) return;
      setState(() {
        _resepHistory = list;
        _loadingHistory = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _resepHistory = [];
        _loadingHistory = false;
      });
    }
  }

  int _resolveGuideStep() {
    final targetObatId = _resolvedObatId;
    if (targetObatId != null) {
      final related =
          _resepHistory.where((r) => r.obatId == targetObatId).toList();
      if (related.any((r) => r.isApproved && !r.isUsedInActiveOrder)) {
        return 2; // Siap Checkout
      }
      if (related.any((r) => r.isPending)) {
        return 1; // Menunggu Validasi Apoteker
      }
    }
    return 0; // Unggah Foto
  }

  void _showSnack(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  String? _detectImageExtension(Uint8List bytes) {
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

  void _applyPickedBytes(Uint8List bytes) {
    if (bytes.length > _maxFileBytes) {
      _showSnack('Ukuran foto resep maksimal 2 MB.', Colors.red);
      return;
    }

    final ext = _detectImageExtension(bytes);
    if (ext == null) {
      _showSnack(
        'Format foto resep hanya boleh JPG, JPEG, atau PNG.',
        Colors.red,
      );
      return;
    }

    if (!mounted) return;
    setState(() {
      _imageBytes = bytes;
      _imageFilename = 'resep_${DateTime.now().millisecondsSinceEpoch}.$ext';
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      if (kIsWeb && source == ImageSource.camera) {
        final capture = await capturePhotoFromWebCamera(context);
        if (!mounted) return;
        if (capture.bytes != null) {
          _applyPickedBytes(capture.bytes!);
          return;
        }
        if (capture.errorMessage != null) {
          _showSnack(capture.errorMessage!, Colors.red);
          return;
        }
        if (!capture.unsupported) {
          return;
        }
      }

      final pickedFile = await _picker.pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.rear,
        imageQuality: 75,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (pickedFile == null) return;

      final bytes = await pickedFile.readAsBytes();
      _applyPickedBytes(bytes);
    } catch (e) {
      debugPrint("Error ambil gambar: $e");
      _showSnack(
        source == ImageSource.camera
            ? 'Gagal membuka kamera. Pastikan izin kamera diaktifkan atau pilih foto dari Galeri.'
            : 'Gagal memilih gambar resep.',
        Colors.red,
      );
    }
  }

  int? get _resolvedObatId {
    if (widget.obat != null) return widget.obat!.id;
    if (widget.obatId != null) return int.tryParse(widget.obatId!);
    return null;
  }

  String? get _resolvedNamaObat {
    if (widget.namaObat != null && widget.namaObat!.isNotEmpty) {
      return widget.namaObat;
    }
    return widget.obat?.nama;
  }

  Future<void> _handleUpload() async {
    if (_imageBytes == null || _imageFilename == null) return;
    final targetObatId = _resolvedObatId;
    if (targetObatId == null) {
      _showSnack(
        'Produk obat keras tidak teridentifikasi. Silakan pilih obat dari katalog atau keranjang.',
        Colors.red,
      );
      return;
    }

    setState(() => _isUploading = true);

    final result = await ApiService.uploadPrescription(
      bytes: _imageBytes!,
      filename: _imageFilename!,
      obatId: targetObatId,
      orderId: widget.orderId,
    );

    if (!mounted) return;

    setState(() => _isUploading = false);

    if (result.success) {
      final int? resepId = result.data?['id'] != null
          ? int.tryParse(result.data!['id'].toString())
          : null;

      if (resepId != null) {
        if (widget.obat != null) {
          await CartService.ensureItemWithResep(widget.obat!, resepId);
        } else {
          await CartService.attachResepToItem(targetObatId, resepId);
        }
      }

      if (!mounted) return;
      _showSnack(
        resepId != null
            ? "Resep #$resepId berhasil dikirim! Produk berada di keranjang menunggu validasi staf."
            : result.message,
        Colors.green,
      );
      Navigator.pop(context, resepId);
    } else {
      _showSnack(result.message, Colors.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentStep = _resolveGuideStep();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Upload Resep",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Panduan Alur 3 Tahap
            _ResepThreeStepGuide(currentStep: currentStep),
            const SizedBox(height: 18),

            Text(
              _resolvedNamaObat != null && _resolvedNamaObat!.isNotEmpty
                  ? "Resep untuk: $_resolvedNamaObat"
                  : "Upload Foto Resep Dokter",
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              "Foto resep asli Anda (JPG/JPEG/PNG, maks. 2 MB) agar apoteker kami dapat memvalidasi obat keras.",
              style: TextStyle(
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),

            // Area Preview (InteractiveViewer untuk pinch-to-zoom sebelum kirim)
            Container(
              width: double.infinity,
              height: 270,
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: colorScheme.primary.withValues(
                    alpha: _imageBytes != null ? 0.5 : 0.25,
                  ),
                  width: 1.6,
                ),
              ),
              child: _imageBytes == null
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.camera_alt_outlined,
                          size: 68,
                          color: colorScheme.primary.withValues(alpha: 0.45),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          "Belum ada foto resep dipilih",
                          style: TextStyle(color: Colors.grey, fontSize: 13),
                        ),
                      ],
                    )
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          InteractiveViewer(
                            minScale: 1.0,
                            maxScale: 3.5,
                            child: Image.memory(
                              _imageBytes!,
                              fit: BoxFit.contain,
                            ),
                          ),
                          Positioned(
                            bottom: 8,
                            right: 8,
                            child: IgnorePointer(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.58),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.zoom_in_rounded,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Cubit untuk zoom',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: _isUploading
                          ? null
                          : () => _pickImage(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt, size: 18),
                      label: const Text("Kamera"),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: _isUploading
                          ? null
                          : () => _pickImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library, size: 18),
                      label: const Text("Galeri"),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: (_imageBytes == null || _isUploading)
                    ? null
                    : _handleUpload,
                style: ElevatedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isUploading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Text(
                        "Kirim Resep Sekarang",
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),

            const SizedBox(height: 28),

            // Bagian Riwayat Resep Saya
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Riwayat Resep Saya',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  tooltip: 'Muat ulang riwayat resep',
                  onPressed: _loadingHistory ? null : _loadResepHistory,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (_loadingHistory)
              const Column(
                children: [
                  DropdownFieldSkeleton(),
                  DropdownFieldSkeleton(),
                ],
              )
            else if (_resepHistory.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: colorScheme.outline.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  'Belum ada riwayat unggahan resep.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  ),
                ),
              )
            else
              Column(
                children: _resepHistory
                    .map((resep) => _ResepHistoryCard(resep: resep))
                    .toList(),
              ),
          ],
        ),
      ),
    );
  }
}

class _ResepThreeStepGuide extends StatelessWidget {
  const _ResepThreeStepGuide({required this.currentStep});

  final int currentStep;

  static const List<(IconData, String)> _steps = [
    (Icons.photo_camera_outlined, 'Unggah\nFoto'),
    (Icons.verified_user_outlined, 'Validasi\nApoteker'),
    (Icons.shopping_bag_outlined, 'Siap\nCheckout'),
  ];

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: isDark ? 0.3 : 0.16),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(_steps.length, (index) {
          final (icon, label) = _steps[index];
          final bool isDone = index < currentStep;
          final bool isActive = index == currentStep;
          final Color accent =
              isDone ? AppColors.success : colorScheme.primary;
          final Color inactive =
              isDark ? Colors.grey.shade700 : Colors.grey.shade300;

          return Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 2,
                        color: index == 0
                            ? Colors.transparent
                            : (index <= currentStep ? accent : inactive),
                      ),
                    ),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (isDone || isActive)
                            ? accent.withValues(alpha: isDone ? 1.0 : 0.14)
                            : inactive.withValues(alpha: 0.4),
                        border: Border.all(
                          color: (isDone || isActive) ? accent : inactive,
                          width: isActive ? 2 : 1,
                        ),
                      ),
                      child: Icon(
                        isDone ? Icons.check_rounded : icon,
                        size: 17,
                        color: isDone
                            ? Colors.white
                            : isActive
                                ? accent
                                : Colors.grey,
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: 2,
                        color: index == _steps.length - 1
                            ? Colors.transparent
                            : (index < currentStep ? accent : inactive),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.2,
                    fontWeight:
                        (isDone || isActive) ? FontWeight.w700 : FontWeight.w500,
                    color: (isDone || isActive)
                        ? colorScheme.onSurface
                        : Colors.grey,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _ResepHistoryCard extends StatelessWidget {
  const _ResepHistoryCard({required this.resep});

  final ResepItem resep;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color statusColor;
    final Color statusBg;
    final IconData statusIcon;

    if (resep.isApproved) {
      statusColor = isDark ? Colors.green.shade300 : Colors.green.shade700;
      statusBg = isDark
          ? AppColors.success.withValues(alpha: 0.18)
          : const Color(0xFFE8F5E9);
      statusIcon = Icons.verified_rounded;
    } else if (resep.isRejected) {
      statusColor = isDark ? Colors.red.shade300 : Colors.red.shade700;
      statusBg = isDark
          ? AppColors.danger.withValues(alpha: 0.2)
          : const Color(0xFFFFEBEE);
      statusIcon = Icons.cancel_rounded;
    } else {
      statusColor = isDark ? Colors.amber.shade300 : Colors.orange.shade800;
      statusBg = isDark
          ? AppColors.warning.withValues(alpha: 0.2)
          : const Color(0xFFFFF8E1);
      statusIcon = Icons.hourglass_top_rounded;
    }

    return Card(
      color: colorScheme.surface,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: statusColor.withValues(alpha: 0.28)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        resep.obatNama ?? 'Resep #${resep.id}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      if (resep.createdAt != null &&
                          resep.createdAt!.isNotEmpty)
                        Text(
                          'Resep #${resep.id} • ${resep.createdAt!}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 13, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        resep.statusLabel,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (resep.isRejected) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  (resep.catatan != null && resep.catatan!.trim().isNotEmpty)
                      ? resep.catatan!
                      : 'Foto resep tidak dapat divalidasi. Pastikan foto jelas dan unggah ulang.',
                  style: TextStyle(fontSize: 11.5, color: statusColor),
                ),
              ),
            ] else if (resep.isApproved) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  resep.isUsedInActiveOrder
                      ? 'Sudah digunakan pada pesanan ${resep.orderCode ?? ''}'.trim()
                      : 'Siap digunakan untuk checkout di Keranjang',
                  style: TextStyle(fontSize: 11.5, color: statusColor),
                ),
              ),
            ],
            if (resep.fotoResep != null) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => showProtectedResepPreviewDialog(
                    context,
                    resepId: resep.id,
                    statusLabel: resep.statusLabel,
                    imageUrl: resep.fotoResep,
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.zoom_in_rounded, size: 15),
                  label: const Text(
                    'Lihat Foto',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
