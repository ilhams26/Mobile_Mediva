import 'package:flutter/foundation.dart';

class ApiConfig {
  ApiConfig._();

  // Domain produksi terkonfirmasi dari konfigurasi deployment proyek (Web/.env.local).
  // Override saat build/run via: --dart-define=API_HOST=https://api.mediva.my.id
  static const String _configuredHost = String.fromEnvironment('API_HOST');
  static const String productionHost = 'https://api.mediva.my.id';
  static const String debugDefaultHost = 'http://localhost:8000';

  static String get host {
    final raw = _configuredHost.trim().isNotEmpty
        ? _configuredHost.trim()
        : (kReleaseMode ? productionHost : debugDefaultHost);
    final normalized =
        raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;

    if (kReleaseMode && !normalized.startsWith('https://')) {
      throw StateError(
        'Release build wajib menggunakan HTTPS untuk API_HOST. Nilai saat ini tidak aman: $normalized',
      );
    }

    return normalized;
  }

  static String get baseUrl => '$host/api';

  static String get storageUrl => '$host/storage';

  static const String tokenKey = 'mediva_token';

  static const String cartKey = 'mediva_cart';

  static const Map<String, String> imageHeaders = {};

  /// URL endpoint terproteksi untuk membaca foto resep dengan autentikasi Sanctum.
  static String resepPhotoUrl(int resepId) => '$baseUrl/resep/$resepId/foto';

  static String? resolveImageUrl(String? path) {
    if (path == null) return null;
    final trimmed = path.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      final parsed = Uri.tryParse(trimmed);
      final hostUri = Uri.tryParse(host);
      if (parsed != null && hostUri != null && hostUri.host.isNotEmpty) {
        if ((parsed.host == 'localhost' || parsed.host == '127.0.0.1') &&
            (parsed.path.startsWith('/storage/') ||
                parsed.path.startsWith('/api/'))) {
          return Uri(
            scheme: hostUri.scheme,
            host: hostUri.host,
            port: hostUri.hasPort ? hostUri.port : null,
            path: parsed.path,
            query: parsed.hasQuery ? parsed.query : null,
          ).toString();
        }
        if (parsed.scheme == 'http' &&
            (hostUri.scheme == 'https' || kReleaseMode) &&
            parsed.host == hostUri.host) {
          return parsed.replace(scheme: 'https').toString();
        }
      }
      return trimmed;
    }

    final cleanPath = trimmed.startsWith('/') ? trimmed.substring(1) : trimmed;
    if (cleanPath.startsWith('api/') || cleanPath.startsWith('storage/')) {
      return '$host/$cleanPath';
    }
    return '$storageUrl/$cleanPath';
  }
}
