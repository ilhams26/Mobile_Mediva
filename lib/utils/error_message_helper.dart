import 'dart:async';

/// Utility untuk menyeragamkan seluruh pesan error & exception ke Bahasa Indonesia
/// agar tidak ada pesan teknis/bahasa Inggris (seperti "Too Many Attempts.") yang tampil ke pengguna.
class ErrorMessageHelper {
  ErrorMessageHelper._();

  /// Normalisasi pesan error dari server atau status HTTP menjadi Bahasa Indonesia yang konsisten.
  static String normalize(
    String? rawMessage, {
    int? statusCode,
    String fallback = 'Terjadi kesalahan. Silakan coba lagi.',
  }) {
    final cleaned = _stripTechnicalPrefix((rawMessage ?? '').trim());
    final lower = cleaned.toLowerCase();

    if (statusCode == 429 ||
        lower.contains('too many attempts') ||
        lower.contains('too many requests') ||
        lower.contains('rate limit')) {
      return 'Terlalu banyak percobaan. Silakan coba lagi nanti.';
    }

    if (cleaned.isEmpty) {
      return _defaultByStatus(statusCode, fallback);
    }

    if (lower == 'unauthenticated.' ||
        lower == 'unauthenticated' ||
        lower.contains('token expired') ||
        lower.contains('invalid token')) {
      return 'Sesi Anda telah berakhir. Silakan masuk kembali.';
    }

    if (lower == 'forbidden' ||
        lower == 'forbidden.' ||
        lower == 'unauthorized' ||
        lower.contains('this action is unauthorized')) {
      return 'Anda tidak memiliki akses untuk melakukan tindakan ini.';
    }

    if (lower == 'not found' || lower == 'not found.') {
      return 'Data atau layanan tidak ditemukan.';
    }

    if (lower.contains('method not allowed')) {
      return 'Metode permintaan tidak diizinkan.';
    }

    if (lower.contains('the given data was invalid')) {
      return 'Data yang dimasukkan tidak valid. Periksa kembali isian Anda.';
    }

    if (lower.contains('csrf token mismatch') || lower.contains('page expired')) {
      return 'Sesi kedaluwarsa. Silakan muat ulang dan coba lagi.';
    }

    if (lower == 'server error' ||
        lower == 'internal server error' ||
        lower.contains('sqlstate')) {
      return 'Terjadi kesalahan pada server. Silakan coba beberapa saat lagi.';
    }

    if (lower.contains('service unavailable')) {
      return 'Layanan sedang tidak tersedia. Silakan coba beberapa saat lagi.';
    }

    if (lower.contains('bad gateway') || lower.contains('gateway timeout')) {
      return 'Server sedang sibuk. Silakan coba beberapa saat lagi.';
    }

    if (lower.contains('socketexception') ||
        lower.contains('failed host lookup') ||
        lower.contains('connection refused') ||
        lower.contains('clientexception')) {
      return 'Gagal terhubung ke server. Periksa koneksi internet Anda.';
    }

    if (lower.contains('timeoutexception') || lower.contains('timed out')) {
      return 'Waktu koneksi habis. Periksa koneksi internet Anda lalu coba lagi.';
    }

    return cleaned;
  }

  /// Konversi objek exception Dart/Flutter ke pesan Bahasa Indonesia yang ramah pengguna.
  static String fromException(
    Object error, {
    String fallback = 'Gagal terhubung ke server. Periksa koneksi internet Anda.',
  }) {
    if (error is TimeoutException) {
      return 'Waktu koneksi habis. Periksa koneksi internet Anda lalu coba lagi.';
    }

    if (error is FormatException) {
      return 'Format data dari server tidak valid. Silakan coba lagi.';
    }

    final raw = error.toString().toLowerCase();
    if (raw.contains('socketexception') ||
        raw.contains('failed host lookup') ||
        raw.contains('connection refused') ||
        raw.contains('network is unreachable') ||
        raw.contains('connection closed') ||
        raw.contains('clientexception')) {
      return 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
    }

    if (raw.contains('handshakeexception') || raw.contains('tlsexception')) {
      return 'Koneksi aman ke server gagal. Periksa jaringan Anda.';
    }

    if (raw.contains('timeout')) {
      return 'Waktu koneksi habis. Periksa koneksi internet Anda lalu coba lagi.';
    }

    return fallback;
  }

  static String _defaultByStatus(int? statusCode, String fallback) {
    switch (statusCode) {
      case 400:
        return 'Permintaan tidak valid. Periksa kembali data Anda.';
      case 401:
        return 'Sesi Anda telah berakhir. Silakan masuk kembali.';
      case 403:
        return 'Anda tidak memiliki akses untuk melakukan tindakan ini.';
      case 404:
        return 'Data atau layanan tidak ditemukan.';
      case 405:
        return 'Metode permintaan tidak diizinkan.';
      case 422:
        return 'Data yang dimasukkan tidak valid. Periksa kembali isian Anda.';
      case 429:
        return 'Terlalu banyak percobaan. Silakan coba lagi nanti.';
      case 500:
      case 502:
      case 503:
      case 504:
        return 'Terjadi kesalahan pada server. Silakan coba beberapa saat lagi.';
      default:
        return fallback;
    }
  }

  static String _stripTechnicalPrefix(String text) {
    return text.replaceFirst(
      RegExp(r'^(Exception|Error)\s*:\s*', caseSensitive: false),
      '',
    );
  }
}
