import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import 'web_camera_result.dart';

Future<WebCameraCaptureResult> capturePhotoFromWebCamera(
  BuildContext context,
) async {
  try {
    final JSAny? mediaDevices = web.window.navigator.mediaDevices as JSAny?;
    if (mediaDevices.isUndefinedOrNull) {
      return const WebCameraCaptureResult(unsupported: true);
    }
  } catch (_) {
    return const WebCameraCaptureResult(unsupported: true);
  }

  final result = await showDialog<WebCameraCaptureResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _WebCameraDialog(),
  );

  return result ?? const WebCameraCaptureResult();
}

class _WebCameraDialog extends StatefulWidget {
  const _WebCameraDialog();

  @override
  State<_WebCameraDialog> createState() => _WebCameraDialogState();
}

class _WebCameraDialogState extends State<_WebCameraDialog> {
  static const int _maxDimension = 1200;

  web.HTMLVideoElement? _videoElement;
  web.MediaStream? _stream;
  bool _isInitializing = true;
  bool _isCapturing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    final mediaDevices = web.window.navigator.mediaDevices;

    try {
      final rearConstraints = web.MediaStreamConstraints(
        video: {'facingMode': {'ideal': 'environment'}}.jsify()!,
        audio: false.toJS,
      );
      final stream = await mediaDevices.getUserMedia(rearConstraints).toDart;
      if (!mounted) {
        _stopStreamTracks(stream);
        return;
      }
      _stream = stream;
      _attachStream();
      setState(() {
        _isInitializing = false;
      });
      return;
    } catch (_) {
      // Fallback ke kamera default perangkat (misalnya webcam laptop).
    }

    try {
      final defaultConstraints = web.MediaStreamConstraints(
        video: true.toJS,
        audio: false.toJS,
      );
      final stream = await mediaDevices.getUserMedia(defaultConstraints).toDart;
      if (!mounted) {
        _stopStreamTracks(stream);
        return;
      }
      _stream = stream;
      _attachStream();
      setState(() {
        _isInitializing = false;
      });
    } catch (e) {
      if (!mounted) return;
      final detail = e.toString().toLowerCase();
      String message =
          'Gagal mengakses kamera. Pastikan perangkat memiliki kamera dan coba lagi.';
      if (detail.contains('notallowed') || detail.contains('permission')) {
        message =
            'Izin kamera ditolak. Aktifkan izin kamera pada browser lalu coba lagi.';
      } else if (detail.contains('notfound') || detail.contains('device')) {
        message =
            'Perangkat kamera tidak ditemukan. Silakan gunakan tombol Galeri.';
      }
      setState(() {
        _isInitializing = false;
        _errorMessage = message;
      });
    }
  }

  void _attachStream() {
    final video = _videoElement;
    final stream = _stream;
    if (video == null || stream == null) return;

    video.srcObject = stream;
    try {
      unawaited(
        video.play().toDart.then<void>((_) {}, onError: (_) {}),
      );
    } catch (_) {
      // Abaikan jika browser menunda autoplay sementara.
    }
  }

  void _stopStreamTracks(web.MediaStream? stream) {
    if (stream == null) return;
    try {
      final tracks = stream.getTracks().toDart;
      for (final track in tracks) {
        track.stop();
      }
    } catch (_) {}
  }

  void _releaseCamera() {
    _stopStreamTracks(_stream);
    _stream = null;
    try {
      _videoElement?.srcObject = null;
    } catch (_) {}
  }

  void _close([WebCameraCaptureResult? result]) {
    _releaseCamera();
    if (mounted) {
      Navigator.of(context).pop(result ?? const WebCameraCaptureResult());
    }
  }

  Future<void> _capturePhoto() async {
    final video = _videoElement;
    if (_isCapturing || video == null || _stream == null) return;

    final rawWidth = video.videoWidth;
    final rawHeight = video.videoHeight;
    if (rawWidth <= 0 || rawHeight <= 0) {
      setState(() {
        _errorMessage = 'Kamera belum siap. Tunggu sebentar lalu coba lagi.';
      });
      return;
    }

    setState(() => _isCapturing = true);

    try {
      final scale = math.min(
        1.0,
        _maxDimension / math.max(rawWidth, rawHeight),
      );
      final targetWidth = math.max(1, (rawWidth * scale).round());
      final targetHeight = math.max(1, (rawHeight * scale).round());

      final canvas =
          web.document.createElement('canvas') as web.HTMLCanvasElement;
      canvas.width = targetWidth;
      canvas.height = targetHeight;

      final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
      if (ctx == null) {
        _close(
          const WebCameraCaptureResult(
            errorMessage: 'Gagal memproses gambar dari kamera.',
          ),
        );
        return;
      }

      ctx.drawImage(video, 0, 0, targetWidth, targetHeight);
      final dataUrl = canvas.toDataURL('image/jpeg', 0.82.toJS);
      final commaIndex = dataUrl.indexOf(',');
      if (commaIndex < 0) {
        _close(
          const WebCameraCaptureResult(
            errorMessage: 'Gagal membaca hasil foto dari kamera.',
          ),
        );
        return;
      }

      final bytes = base64Decode(dataUrl.substring(commaIndex + 1));
      _close(WebCameraCaptureResult(bytes: bytes));
    } catch (_) {
      _close(
        const WebCameraCaptureResult(
          errorMessage: 'Gagal mengambil foto dari kamera.',
        ),
      );
    }
  }

  @override
  void dispose() {
    _releaseCamera();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.camera_alt, color: colorScheme.primary),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Ambil Foto Resep',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: _isCapturing ? null : () => _close(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Container(
                    color: Colors.black,
                    child: _errorMessage != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.videocam_off_outlined,
                                    color: Colors.white70,
                                    size: 40,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    _errorMessage!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : Stack(
                            fit: StackFit.expand,
                            children: [
                              HtmlElementView.fromTagName(
                                tagName: 'video',
                                onElementCreated: (Object element) {
                                  final video =
                                      element as web.HTMLVideoElement;
                                  video.autoplay = true;
                                  video.muted = true;
                                  video.playsInline = true;
                                  video.style.width = '100%';
                                  video.style.height = '100%';
                                  video.style.objectFit = 'cover';
                                  _videoElement = video;
                                  _attachStream();
                                },
                              ),
                              if (_isInitializing)
                                const ColoredBox(
                                  color: Colors.black54,
                                  child: Center(
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isCapturing ? null : () => _close(),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed:
                          (_isInitializing ||
                              _isCapturing ||
                              _errorMessage != null)
                          ? null
                          : _capturePhoto,
                      icon: _isCapturing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.camera),
                      label: const Text('Ambil Foto'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
