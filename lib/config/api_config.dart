class ApiConfig {
  ApiConfig._();

  // Environment host dapat diubah via:
  // flutter run --dart-define=API_HOST=https://kelompok9.my.id
  static const String host = String.fromEnvironment(
    'API_HOST',
    defaultValue: 'https://premonarchial-unguerdoned-myrta.ngrok-free.dev',
  );
  // static const String host = String.fromEnvironment(
  //   'API_HOST',
  //   defaultValue: 'https://deon-experimental-dalton.ngrok-free.dev',
  // );

  /// Base URL untuk semua endpoint REST API.
  static const String baseUrl = '$host/api';

  /// Base URL untuk mengakses file di Laravel storage.
  static const String storageUrl = '$host/storage';

  /// Key untuk menyimpan Laravel Sanctum Bearer Token di SharedPreferences.
  static const String tokenKey = 'mediva_token';

  /// Key untuk menyimpan data keranjang di SharedPreferences.
  static const String cartKey = 'mediva_cart';

  /// Header tambahan agar pemuatan gambar melewati interstitial ngrok-free.dev.
  static const Map<String, String> imageHeaders = {
    'ngrok-skip-browser-warning': 'true',
  };

  /// Menyelesaikan URL gambar obat dengan aman:
  /// - Menangani path relatif dengan atau tanpa prefix `storage/`
  /// - Mengganti origin localhost/127.0.0.1 ke host aktif jika perlu
  /// - Meng-upgrade skema `http://` ke `https://` jika host aktif memakai HTTPS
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
