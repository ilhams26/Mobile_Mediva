class ApiConfig {
  ApiConfig._();

  // Environment host dapat diubah via:
  // flutter run --dart-define=API_HOST=https://kelompok9.my.id
  static const String host = String.fromEnvironment(
    'API_HOST',
    defaultValue: 'http://10.0.2.2:8000',
  );

  /// Base URL untuk semua endpoint REST API.
  static const String baseUrl = '$host/api';

  /// Base URL untuk mengakses file di Laravel storage.
  static const String storageUrl = '$host/storage';

  /// Key untuk menyimpan Laravel Sanctum Bearer Token di SharedPreferences.
  static const String tokenKey = 'mediva_token';

  /// Key untuk menyimpan data keranjang di SharedPreferences.
  static const String cartKey = 'mediva_cart';

  /// Menyelesaikan URL gambar obat dengan aman:
  /// jika sudah berupa URL absolut, langsung dikembalikan.
  static String? resolveImageUrl(String? path) {
    if (path == null) return null;
    final trimmed = path.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final cleanPath = trimmed.startsWith('/') ? trimmed.substring(1) : trimmed;
    return '$storageUrl/$cleanPath';
  }
}
