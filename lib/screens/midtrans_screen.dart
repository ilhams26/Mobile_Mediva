import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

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
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();

    final String midtransUrl =
        (widget.redirectUrl != null && widget.redirectUrl!.isNotEmpty)
            ? widget.redirectUrl!
            : 'https://app.sandbox.midtrans.com/snap/v4/redirection/${widget.snapToken}';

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
            if (request.url.contains('kelompok9.my.id') ||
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
      ..loadRequest(Uri.parse(midtransUrl));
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
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
             Center(child: CircularProgressIndicator(color: colorScheme.primary)),
        ],
      ),
    );
  }
}
