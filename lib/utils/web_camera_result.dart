import 'dart:typed_data';

class WebCameraCaptureResult {
  final Uint8List? bytes;
  final bool unsupported;
  final String? errorMessage;

  const WebCameraCaptureResult({
    this.bytes,
    this.unsupported = false,
    this.errorMessage,
  });
}
