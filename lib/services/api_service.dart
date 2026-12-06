import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../config/api_config.dart';
import '../models/api_result.dart';
import '../models/login_result.dart';
import '../models/medicine.dart';
import '../models/medicine_category.dart';
import '../models/notification_item.dart';
import '../models/user_profile.dart';
import 'http_client.dart';

class ApiService {
  ApiService._();

  // URL storage untuk akses file gambar dari Laravel.
  static String get storageUrl => ApiConfig.storageUrl;

  /// Normalisasi URL foto obat agar tidak menggandakan `storageUrl` jika sudah absolut.
  static String? resolveImageUrl(String? path) => ApiConfig.resolveImageUrl(path);

  static Map<String, dynamic> _decodeMap(String body) {
    if (body.isEmpty) return {};
    try {
      final decoded = json.decode(body);
      return decoded is Map<String, dynamic> ? decoded : {};
    } catch (_) {
      return {};
    }
  }

  static String _extractErrorMessage(Map<String, dynamic> body, String fallback) {
    final errors = body['errors'];
    if (errors is Map<String, dynamic> && errors.isNotEmpty) {
      final firstValue = errors.values.first;
      if (firstValue is List && firstValue.isNotEmpty) {
        return firstValue.first.toString();
      }
      if (firstValue != null) {
        return firstValue.toString();
      }
    }
    final msg = body['message']?.toString();
    return (msg != null && msg.isNotEmpty) ? msg : fallback;
  }

  // Auth
  static Future<LoginResult> loginPembeli(String loginId, String password) async {
    try {
      final response = await HttpClient.postJson(
        '/login',
        authenticated: false,
        body: {'login_id': loginId, 'password': password},
      );

      final Map<String, dynamic> body = _decodeMap(response.body);

      if (response.statusCode == 200) {
        final Map<String, dynamic> payload =
            body['data'] is Map<String, dynamic>
                ? body['data'] as Map<String, dynamic>
                : body;
        final Map<String, dynamic>? user =
            payload['user'] is Map<String, dynamic>
                ? payload['user'] as Map<String, dynamic>
                : null;
        final String role = user?['role']?.toString().toLowerCase() ?? '';

        if (role != 'pembeli') {
          return const LoginResult(
            success: false,
            message: 'Aplikasi Mobile khusus untuk pengguna dengan role Pembeli.',
            statusCode: 403,
          );
        }

        final String? token = payload['token']?.toString();
        if (token == null || token.isEmpty) {
          return const LoginResult(
            success: false,
            message: 'Token autentikasi tidak ditemukan pada response server.',
            statusCode: 500,
          );
        }

        await HttpClient.saveToken(token);

        return LoginResult(
          success: true,
          token: token,
          message: body['message']?.toString() ?? 'Login berhasil',
          statusCode: response.statusCode,
        );
      }

      if (response.statusCode == 429) {
        final retryHeader = int.tryParse(response.headers['retry-after'] ?? '');
        final retryBody = int.tryParse(
          body['retry_after_seconds']?.toString() ?? '',
        );
        return LoginResult(
          success: false,
          message: _extractErrorMessage(
            body,
            'Terlalu banyak percobaan login. Silakan coba lagi nanti.',
          ),
          retryAfterSeconds: retryBody ?? retryHeader ?? 60,
          statusCode: response.statusCode,
        );
      }

      return LoginResult(
        success: false,
        message: _extractErrorMessage(
          body,
          'Username / Nomor HP atau Password salah.',
        ),
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error Login: $e');
      return const LoginResult(
        success: false,
        message: 'Gagal terhubung ke server.',
        statusCode: 500,
      );
    }
  }

  /// Register pembeli baru .
  static Future<ApiResult> registerPembeli({
    required String username,
    required String noHp,
    required String password,
    required String passwordConfirmation,
  }) async {
    try {
      final response = await HttpClient.postJson(
        '/register',
        authenticated: false,
        body: {
          'username': username,
          'no_hp': noHp,
          'password': password,
          'password_confirmation': passwordConfirmation,
        },
      );

      final body = _decodeMap(response.body);
      final payload = body['data'] is Map<String, dynamic>
          ? body['data'] as Map<String, dynamic>
          : null;

      if (response.statusCode == 200 || response.statusCode == 201) {
        return ApiResult(
          success: true,
          message: body['message']?.toString() ??
              'Pendaftaran berhasil. Silakan verifikasi kode OTP.',
          data: payload,
          statusCode: response.statusCode,
        );
      }

      return ApiResult(
        success: false,
        message: _extractErrorMessage(
          body,
          'Pendaftaran gagal. Periksa kembali data yang dimasukkan.',
        ),
        data: payload,
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error Register: $e');
      return const ApiResult(
        success: false,
        message: 'Gagal terhubung ke server.',
        statusCode: 500,
      );
    }
  }

  /// Verifikasi OTP setelah registrasi. 
  static Future<ApiResult> verifyOtpRegister({
    required String noHp,
    required String otp,
  }) async {
    try {
      final response = await HttpClient.postJson(
        '/verify-otp-register',
        authenticated: false,
        body: {'no_hp': noHp, 'otp': otp},
      );

      final body = _decodeMap(response.body);
      final payload = body['data'] is Map<String, dynamic>
          ? body['data'] as Map<String, dynamic>
          : body;

      if (response.statusCode == 200) {
        final token = payload['token']?.toString();
        if (token != null && token.isNotEmpty) {
          await HttpClient.saveToken(token);
        }
        return ApiResult(
          success: true,
          message: body['message']?.toString() ?? 'Akun berhasil diverifikasi.',
          data: payload,
          statusCode: response.statusCode,
        );
      }

      return ApiResult(
        success: false,
        message: _extractErrorMessage(
          body,
          'Kode OTP tidak valid atau sudah kedaluwarsa.',
        ),
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error Verify OTP Register: $e');
      return const ApiResult(
        success: false,
        message: 'Gagal terhubung ke server.',
        statusCode: 500,
      );
    }
  }

  // OTP & Password 

  /// Kirim OTP ke `identifier.
  static Future<ApiResult> requestForgotPasswordOtp(String identifier) async {
    try {
      final response = await HttpClient.postJson(
        '/forgot-password',
        authenticated: false,
        body: {'identifier': identifier},
      );

      final body = _decodeMap(response.body);
      final payload = body['data'] is Map<String, dynamic>
          ? body['data'] as Map<String, dynamic>
          : null;

      if (response.statusCode == 200) {
        return ApiResult(
          success: true,
          message: body['message']?.toString() ?? 'Kode OTP telah dikirim.',
          data: payload,
          statusCode: response.statusCode,
        );
      }

      return ApiResult(
        success: false,
        message: _extractErrorMessage(body, 'User tidak ditemukan.'),
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error Forgot Password Send OTP: $e');
      return const ApiResult(
        success: false,
        message: 'Gagal terhubung ke server.',
        statusCode: 500,
      );
    }
  }

  /// Verifikasi OTP. 
  static Future<ApiResult> verifyForgotPasswordOtp({
    required String identifier,
    required String otp,
  }) async {
    try {
      final response = await HttpClient.postJson(
        '/verify-otp',
        authenticated: false,
        body: {'identifier': identifier, 'otp': otp},
      );

      final body = _decodeMap(response.body);

      if (response.statusCode == 200) {
        return ApiResult(
          success: true,
          message:
              body['message']?.toString() ?? 'Kode OTP berhasil diverifikasi.',
          statusCode: response.statusCode,
        );
      }

      return ApiResult(
        success: false,
        message: _extractErrorMessage(
          body,
          'Kode OTP tidak valid atau sudah kedaluwarsa.',
        ),
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error Verify OTP Forgot Password: $e');
      return const ApiResult(
        success: false,
        message: 'Gagal terhubung ke server.',
        statusCode: 500,
      );
    }
  }

  /// Reset password. 
  static Future<ApiResult> resetPassword({
    required String identifier,
    required String otp,
    required String password,
    required String passwordConfirmation,
  }) async {
    try {
      final response = await HttpClient.postJson(
        '/reset-password',
        authenticated: false,
        body: {
          'identifier': identifier,
          'otp': otp,
          'password': password,
          'password_confirmation': passwordConfirmation,
        },
      );

      final body = _decodeMap(response.body);

      if (response.statusCode == 200) {
        return ApiResult(
          success: true,
          message: body['message']?.toString() ??
              'Password berhasil direset. Silakan login dengan password baru.',
          statusCode: response.statusCode,
        );
      }

      return ApiResult(
        success: false,
        message: _extractErrorMessage(body, 'Gagal mereset password.'),
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error Reset Password: $e');
      return const ApiResult(
        success: false,
        message: 'Gagal terhubung ke server.',
        statusCode: 500,
      );
    }
  }

  /// Ubah password user yang sedang login. 
  static Future<ApiResult> changePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) async {
    try {
      final response = await HttpClient.postJson(
        '/change-password',
        body: {
          'current_password': currentPassword,
          'password': password,
          'password_confirmation': passwordConfirmation,
        },
      );

      final body = _decodeMap(response.body);

      if (response.statusCode == 200) {
        await HttpClient.clearToken();
        return ApiResult(
          success: true,
          message: body['message']?.toString() ??
              'Password berhasil diubah. Silakan login kembali.',
          statusCode: response.statusCode,
        );
      }

      return ApiResult(
        success: false,
        message: _extractErrorMessage(
          body,
          'Password saat ini salah atau password baru tidak valid.',
        ),
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error Change Password: $e');
      return const ApiResult(
        success: false,
        message: 'Gagal terhubung ke server.',
        statusCode: 500,
      );
    }
  }

  /// Logout user dari Backend dan bersihkan token lokal.
  static Future<void> logout() async {
    try {
      await HttpClient.post('/logout');
    } catch (e) {
      debugPrint('Error Logout: $e');
    } finally {
      await HttpClient.clearToken();
    }
  }

  // Profile

  /// Ambil data profil user yang sedang login.
  static Future<UserProfile?> getProfile() async {
    try {
      var response = await HttpClient.get('/profile');
      if (response.statusCode != 200) {
        response = await HttpClient.get('/user');
      }

      if (response.statusCode == 200) {
        final raw = _decodeMap(response.body);
        final Map<String, dynamic> profileData =
            raw['data'] is Map<String, dynamic>
                ? raw['data'] as Map<String, dynamic>
                : (raw['user'] is Map<String, dynamic>
                    ? raw['user'] as Map<String, dynamic>
                    : raw);
        return UserProfile.fromJson(profileData);
      }
      return null;
    } catch (e) {
      debugPrint('Error Profile: $e');
      return null;
    }
  }

  /// Update data profil user. 
  static Future<ApiResult> updateProfile({
    required String username,
    String? tanggalLahir,
    String? jenisKelamin,
  }) async {
    try {
      final response = await HttpClient.putJson(
        '/profile',
        body: {
          'username': username.trim(),
          'tanggal_lahir':
              (tanggalLahir != null && tanggalLahir.trim().isNotEmpty)
                  ? tanggalLahir.trim()
                  : null,
          'jenis_kelamin':
              (jenisKelamin != null && jenisKelamin.trim().isNotEmpty)
                  ? jenisKelamin.trim()
                  : null,
        },
      );

      final body = _decodeMap(response.body);
      final payload = body['data'] is Map<String, dynamic>
          ? body['data'] as Map<String, dynamic>
          : null;

      if (response.statusCode == 200) {
        return ApiResult(
          success: true,
          message: body['message']?.toString() ?? 'Profil berhasil diperbarui.',
          data: payload,
          statusCode: response.statusCode,
        );
      }

      return ApiResult(
        success: false,
        message: _extractErrorMessage(body, 'Gagal memperbarui profil.'),
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error Update Profile: $e');
      return const ApiResult(
        success: false,
        message: 'Gagal terhubung ke server.',
        statusCode: 500,
      );
    }
  }

  /// Ambil daftar obat publik dengan filter opsional.
  static Future<List<Medicine>> getMedicines({
    String? search,
    int? kategoriId,
    int perPage = 50,
  }) async {
    try {
      final queryParams = <String, String>{
        'per_page': perPage.toString(),
      };
      if (search != null && search.trim().isNotEmpty) {
        queryParams['search'] = search.trim();
      }
      if (kategoriId != null) {
        queryParams['kategori_id'] = kategoriId.toString();
      }

      final response = await HttpClient.get(
        '/katalog/obats',
        authenticated: false,
        queryParams: queryParams,
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> body = _decodeMap(response.body);
        final dynamic dataNode = body['data'];
        final List<dynamic> rawList;
        if (dataNode is Map<String, dynamic>) {
          rawList = (dataNode['data'] as List<dynamic>?) ?? [];
        } else if (dataNode is List<dynamic>) {
          rawList = dataNode;
        } else {
          rawList = [];
        }
        return rawList
            .whereType<Map<String, dynamic>>()
            .map(Medicine.fromJson)
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('Error Fetch Medicines: $e');
      return [];
    }
  }

  /// Ambil daftar kategori obat publik.
  static Future<List<MedicineCategory>> getCategories() async {
    try {
      final response = await HttpClient.get(
        '/katalog/kategoris',
        authenticated: false,
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> body = _decodeMap(response.body);
        final dynamic dataNode = body['data'];
        final List<dynamic> rawList = dataNode is List<dynamic> ? dataNode : [];
        return rawList
            .whereType<Map<String, dynamic>>()
            .map(MedicineCategory.fromJson)
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('Error Fetch Categories: $e');
      return [];
    }
  }

  /// Ambil semua notifikasi user.
  static Future<List<NotificationItem>> getNotifications() async {
    try {
      final response = await HttpClient.get('/notifications');

      if (response.statusCode == 200) {
        final List<dynamic> rawList =
            json.decode(response.body)['data'] ?? [];
        return rawList.map((e) => NotificationItem.fromJson(e)).toList();
      }
      return [];
    } catch (e) {
      debugPrint('Error Fetch Notifications: $e');
      return [];
    }
  }

  /// Ambil jumlah notifikasi belum dibaca.
  static Future<int> getUnreadNotificationCount() async {
    try {
      final response = await HttpClient.get('/notifications/unread-count');

      if (response.statusCode == 200) {
        return json.decode(response.body)['unread_count'] ?? 0;
      }
      return 0;
    } catch (e) {
      debugPrint('Error Fetch Unread Count: $e');
      return 0;
    }
  }

  /// Tandai notifikasi sebagai sudah dibaca.
  static Future<bool> markNotificationAsRead(String id) async {
    try {
      final response = await HttpClient.patch('/notifications/$id');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Error Mark as Read: $e');
      return false;
    }
  }

  /// Ambil semua pesanan user yang sedang login.
  static Future<List<dynamic>> getOrders() async {
    try {
      final response = await HttpClient.get('/orders');

      if (response.statusCode == 200) {
        return json.decode(response.body)['data'] ?? [];
      }
      return [];
    } catch (e) {
      debugPrint('Error Fetch Orders: $e');
      return [];
    }
  }

  /// Proses checkout ke Midtrans dan kembalikan snap token + order code.
  static Future<Map<String, dynamic>?> checkoutMidtrans(
    List<Map<String, dynamic>> items,
  ) async {
    try {
      final response = await HttpClient.postJson(
        '/midtrans/checkout',
        body: {'items': items},
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      return null;
    } catch (e) {
      debugPrint('Error Checkout: $e');
      return null;
    }
  }

  // ── Prescription ──────────────────────────────────────────────────────

  /// Upload foto resep dokter untuk obat keras.
  static Future<bool> uploadPrescription(
    String filePath,
    String obatId,
  ) async {
    try {
      final response = await HttpClient.uploadFile(
        '/prescriptions/upload',
        fileField: 'image',
        filePath: filePath,
        fields: {'obat_id': obatId},
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('Error Upload: $e');
      return false;
    }
  }
}
