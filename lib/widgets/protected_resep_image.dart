import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../config/api_config.dart';
import '../services/http_client.dart';

enum _ResepImageState { loading, ready, unauthorized, error }

/// Menampilkan foto resep dokter dari endpoint terproteksi menggunakan
/// header Authorization Bearer Token (bukan Image.network publik).
class ProtectedResepImage extends StatefulWidget {
  const ProtectedResepImage({
    super.key,
    required this.resepId,
    this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.fetcher,
  });

  final int resepId;
  final String? imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;

  /// Hook opsional untuk pengujian widget tanpa jaringan live.
  final Future<http.Response> Function(String url)? fetcher;

  @override
  State<ProtectedResepImage> createState() => _ProtectedResepImageState();
}

class _ProtectedResepImageState extends State<ProtectedResepImage> {
  _ResepImageState _state = _ResepImageState.loading;
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(covariant ProtectedResepImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resepId != widget.resepId ||
        oldWidget.imageUrl != widget.imageUrl) {
      _loadImage();
    }
  }

  Future<void> _loadImage() async {
    if (!mounted) return;
    setState(() {
      _state = _ResepImageState.loading;
      _bytes = null;
    });

    final url = widget.imageUrl?.trim().isNotEmpty == true
        ? widget.imageUrl!.trim()
        : ApiConfig.resepPhotoUrl(widget.resepId);

    try {
      final response = widget.fetcher != null
          ? await widget.fetcher!(url)
          : await HttpClient.getBinary(url);

      if (!mounted) return;

      if (response.statusCode == 401 || response.statusCode == 403) {
        setState(() => _state = _ResepImageState.unauthorized);
        return;
      }

      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        setState(() {
          _bytes = response.bodyBytes;
          _state = _ResepImageState.ready;
        });
        return;
      }

      setState(() => _state = _ResepImageState.error);
    } catch (_) {
      if (!mounted) return;
      setState(() => _state = _ResepImageState.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    switch (_state) {
      case _ResepImageState.loading:
        return SizedBox(
          width: widget.width,
          height: widget.height ?? 200,
          child: const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text(
                  'Memuat foto resep...',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
        );

      case _ResepImageState.unauthorized:
        return Container(
          width: widget.width,
          height: widget.height ?? 200,
          padding: const EdgeInsets.all(16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.amber.shade200),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 36, color: Colors.amber.shade700),
              const SizedBox(height: 8),
              Text(
                'Akses ditolak. Anda tidak memiliki izin melihat foto resep ini.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.amber.shade900),
              ),
            ],
          ),
        );

      case _ResepImageState.error:
        return Container(
          width: widget.width,
          height: widget.height ?? 200,
          padding: const EdgeInsets.all(16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: colorScheme.outline.withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.broken_image_outlined,
                size: 36,
                color: Colors.grey,
              ),
              const SizedBox(height: 8),
              const Text(
                'Foto resep gagal dimuat.',
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _loadImage,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        );

      case _ResepImageState.ready:
        return Image.memory(
          _bytes!,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          errorBuilder: (_, __, ___) {
            return Container(
              width: widget.width,
              height: widget.height ?? 200,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color:
                    colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.broken_image_outlined,
                    size: 36,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Format foto resep tidak dapat ditampilkan.',
                    style: TextStyle(fontSize: 13, color: Colors.grey),
                  ),
                ],
              ),
            );
          },
        );
    }
  }
}

/// Dialog pratinjau foto resep dokter terproteksi (dengan autentikasi Sanctum).
Future<void> showProtectedResepPreviewDialog(
  BuildContext context, {
  required int resepId,
  String? statusLabel,
  String? imageUrl,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return Dialog(
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Foto Resep #$resepId',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (statusLabel != null && statusLabel.isNotEmpty)
                          Text(
                            statusLabel,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(dialogContext).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: ProtectedResepImage(
                    resepId: resepId,
                    imageUrl: imageUrl,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Tutup'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
