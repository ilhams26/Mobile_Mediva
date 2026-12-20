import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../utils/external_url_opener.dart';

class MidtransPaymentScreen extends StatefulWidget {
  final String snapToken;
  final String orderCode;
  final String? redirectUrl;

  const MidtransPaymentScreen({
    super.key,
    required this.snapToken,
    required this.orderCode,
    this.redirectUrl,
  });

  @override
  State<MidtransPaymentScreen> createState() => _MidtransPaymentScreenState();
}

class _MidtransPaymentScreenState extends State<MidtransPaymentScreen> {
  WebViewController? _controller;
  bool _isLoading = true;
  late final String _midtransUrl;
  late final bool _useEmbeddedWebView;
  bool _popupOpened = false;

  @override
  void initState() {
    super.initState();

    _midtransUrl =
        (widget.redirectUrl != null && widget.redirectUrl!.isNotEmpty)
            ? widget.redirectUrl!
            : 'https://app.sandbox.midtrans.com/snap/v4/redirection/${widget.snapToken}';

    _useEmbeddedWebView = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);

    if (_useEmbeddedWebView) {
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (String url) {
              if (!mounted) return;
              setState(() {
                _isLoading = false;
              });
            },
            onNavigationRequest: (NavigationRequest request) {
              // Deteksi callback Midtrans
              if (request.url.contains('mediva.my.id') ||
                  request.url.contains('kelompok9.my.id') ||
                  request.url.contains('ngrok') ||
                  request.url.contains('finish') ||
                  request.url.contains('localhost') ||
                  request.url.contains('10.0.2.2') ||
                  request.url.contains('103.174.237.194')) {
                if (mounted) {
                  Navigator.pop(context, true);
                }
                return NavigationDecision.prevent;
              }
              return NavigationDecision.navigate;
            },
          ),
        )
        ..loadRequest(Uri.parse(_midtransUrl));
    } else {
      _isLoading = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openInBrowser();
      });
    }
  }

  Future<void> _openInBrowser() async {
    final opened = await openExternalUrl(_midtransUrl);
    if (!mounted) return;
    setState(() {
      _popupOpened = opened;
    });
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Browser memblokir pop-up. Tekan "Buka Halaman Pembayaran" atau salin tautan pembayaran.',
          ),
        ),
      );
    }
  }

  Future<void> _copyPaymentUrl() async {
    await Clipboard.setData(ClipboardData(text: _midtransUrl));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tautan pembayaran berhasil disalin')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Pembayaran ${widget.orderCode}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 1,
      ),
      body: _useEmbeddedWebView && _controller != null
          ? Stack(
              children: [
                WebViewWidget(controller: _controller!),
                if (_isLoading)
                  Center(
                    child: CircularProgressIndicator(
                      color: colorScheme.primary,
                    ),
                  ),
              ],
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.open_in_new_rounded,
                        size: 56,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Lanjutkan Pembayaran Online',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _popupOpened
                            ? 'Halaman pembayaran telah dibuka di tab baru. Selesaikan pembayaran Anda dalam 15 menit, lalu kembali ke sini untuk cek status.'
                            : 'Tekan tombol di bawah untuk membuka halaman pembayaran online di tab baru.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: colorScheme.onSurface.withValues(alpha: 0.72),
                        ),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _openInBrowser,
                          icon: const Icon(Icons.payment_rounded),
                          label: const Text('Buka Halaman Pembayaran'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.pop(context, true),
                          icon: const Icon(Icons.check_circle_outline_rounded),
                          label: const Text('Saya Sudah Bayar / Cek Status'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _copyPaymentUrl,
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Salin Tautan Pembayaran'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
