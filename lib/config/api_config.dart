class ApiConfig {
  ApiConfig._();

  // Backend Laravel via Cloudflare Tunnel 
  // Override saat run --dart-define=API_HOST=https://api.mediva.my.id
  static const String host = String.fromEnvironment(
    'API_HOST',
    defaultValue: 'http://localhost:8000',
  );

  static const String baseUrl = '$host/api';

  static const String storageUrl = '$host/storage';

  static const String tokenKey = 'mediva_token';

  static const String cartKey = 'mediva_cart';

  static const Map<String, String> imageHeaders = {
    'ngrok-skip-browser-warning': 'true',
  };

  static String? resolveImageUrl(String? path) {
    if (path == null) return null;
    final trimmed = path.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      final parsed = Uri.tryParse(trimmed);
      final hostUri = Uri.tryParse(host);
      if (parsed != null && hostUri != null && hostUri.host.isNotEmpty) {
        if ((parsed.host == 'localhost' || parsed.host == '127.0.0.1') &&
            parsed.path.startsWith('/storage/')) {
          return Uri(
            scheme: hostUri.scheme,
            host: hostUri.host,
            port: hostUri.hasPort ? hostUri.port : null,
            path: parsed.path,
            query: parsed.hasQuery ? parsed.query : null,
          ).toString();
        }
        if (parsed.scheme == 'http' &&
            hostUri.scheme == 'https' &&
            parsed.host == hostUri.host) {
          return parsed.replace(scheme: 'https').toString();
        }
      }
      return trimmed;
    }

    final cleanPath = trimmed.startsWith('/') ? trimmed.substring(1) : trimmed;
    if (cleanPath.startsWith('storage/')) {
      return '$host/$cleanPath';
    }
    return '$storageUrl/$cleanPath';
  }
}
