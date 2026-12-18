import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';

class UploadResepScreen extends StatefulWidget {
  final String? obatId;
  final String? namaObat;
  final int? orderId;
  final bool returnResepId;

  const UploadResepScreen({
    super.key,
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
  static const List<String> _allowedExtensions = ['.jpg', '.jpeg', '.png'];

  File? _image;
  final _picker = ImagePicker();
  bool _isUploading = false;

  void _showSnack(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (pickedFile == null) return;

      final lowerPath = pickedFile.path.toLowerCase();
      final hasValidExt = _allowedExtensions.any(lowerPath.endsWith);
      if (!hasValidExt) {
        _showSnack('Format foto resep hanya boleh JPG, JPEG, atau PNG.', Colors.red);
        return;
      }

      final file = File(pickedFile.path);
      final fileSize = await file.length();
      if (fileSize > _maxFileBytes) {
        _showSnack('Ukuran foto resep maksimal 2 MB.', Colors.red);
        return;
      }

      if (!mounted) return;
      setState(() => _image = file);
    } catch (e) {
      debugPrint("Error ambil gambar: $e");
      _showSnack('Gagal memilih gambar resep.', Colors.red);
    }
  }

  Future<void> _handleUpload() async {
    if (_image == null) return;
    setState(() => _isUploading = true);

    final result = await ApiService.uploadPrescription(
      filePath: _image!.path,
      orderId: widget.orderId,
    );

    if (!mounted) return;

    setState(() => _isUploading = false);

    if (result.success) {
      final int? resepId = result.data?['id'] != null
          ? int.tryParse(result.data!['id'].toString())
          : null;
      _showSnack(
        resepId != null
            ? "Resep #$resepId berhasil dikirim! Menunggu validasi staf."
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
              widget.namaObat != null && widget.namaObat!.isNotEmpty
                  ? "Resep untuk: ${widget.namaObat}"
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
              child: _image == null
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
                      child: Image.file(_image!, fit: BoxFit.cover),
                    ),
            ),
            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text("Kamera"),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.gallery),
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
                onPressed: (_image == null || _isUploading)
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
