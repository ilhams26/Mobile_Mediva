import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../models/medicine.dart';
import '../services/api_service.dart';
import '../services/cart_service.dart';
import '../utils/web_camera_capture.dart';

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
            Text(
              _resolvedNamaObat != null && _resolvedNamaObat!.isNotEmpty
                  ? "Resep untuk: $_resolvedNamaObat"
                  : "Upload Foto Resep Dokter",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              "Foto resep asli Anda (JPG/JPEG/PNG, maks. 2 MB) agar apoteker kami dapat memvalidasi obat keras.",
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 25),

            Container(
              width: double.infinity,
              height: 300,
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: colorScheme.outline.withValues(alpha: 0.5),
                  width: 2,
                ),
              ),
              child: _imageBytes == null
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.camera_alt_outlined,
                          size: 80,
                          color: colorScheme.primary.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          "Belum ada foto",
                          style: TextStyle(color: Colors.grey),
                        ),
                      ],
                    )
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: Image.memory(_imageBytes!, fit: BoxFit.cover),
                    ),
            ),
            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isUploading
                        ? null
                        : () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text("Kamera"),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isUploading
                        ? null
                        : () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library),
                    label: const Text("Galeri"),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: (_imageBytes == null || _isUploading)
                    ? null
                    : _handleUpload,
                child: _isUploading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        "Kirim Resep Sekarang",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
