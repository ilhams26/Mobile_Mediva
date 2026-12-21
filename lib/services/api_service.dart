import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../config/api_config.dart';
import '../models/api_result.dart';
import '../models/login_result.dart';
import '../models/medicine.dart';
import '../models/medicine_category.dart';
import '../models/notification_item.dart';
import '../models/order.dart';
import '../models/paginated_medicines.dart';
import '../models/resep_item.dart';
import '../models/user_profile.dart';
import '../utils/error_message_helper.dart';
import 'ai_chat_service.dart';
import 'home_cache_service.dart';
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

  static String _extractErrorMessage(
    Map<String, dynamic> body,
    String fallback, {
    int? statusCode,
  }) {
    final errors = body['errors'];
    if (errors is Map<String, dynamic> && errors.isNotEmpty) {
      final firstValue = errors.values.first;
      if (firstValue is List && firstValue.isNotEmpty) {
        return ErrorMessageHelper.normalize(
          firstValue.first.toString(),
          statusCode: statusCode,
          fallback: fallback,
        );
      }
      if (firstValue != null) {
        return ErrorMessageHelper.normalize(
          firstValue.toString(),
          statusCode: statusCode,
          fallback: fallback,
        );
      }
    }
    final msg = body['message']?.toString();
    return ErrorMessageHelper.normalize(
      msg,
      statusCode: statusCode,
      fallback: fallback,
    );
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

        HomeCacheService.instance.clearAll();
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
            'Terlalu banyak percobaan. Silakan coba lagi nanti.',
            statusCode: response.statusCode,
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
          statusCode: response.statusCode,
        ),
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error Login: $e');
      return LoginResult(
        success: false,
        message: ErrorMessageHelper.fromException(e),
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
          HomeCacheService.instance.clearAll();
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
      AiChatService.instance.clearSession();
      HomeCacheService.instance.clearAll();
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

  /// Unggah atau ganti foto profil pengguna (`POST /api/profile/avatar`).
  static Future<ApiResult> uploadAvatar({
    required List<int> bytes,
    required String filename,
  }) async {
    try {
      final response = await HttpClient.uploadBytes(
        '/profile/avatar',
        fileField: 'avatar',
        bytes: bytes,
        filename: filename,
      );

      final body = _decodeMap(response.body);
      final payload = body['data'] is Map<String, dynamic>
          ? body['data'] as Map<String, dynamic>
          : null;

      if (response.statusCode == 200) {
        return ApiResult(
          success: true,
          message: body['message']?.toString() ?? 'Foto profil berhasil diperbarui.',
          data: payload,
          statusCode: response.statusCode,
        );
      }

      return ApiResult(
        success: false,
        message: _extractErrorMessage(body, 'Gagal mengunggah foto profil.'),
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error Upload Avatar: $e');
      return const ApiResult(
        success: false,
        message: 'Gagal terhubung ke server.',
        statusCode: 500,
      );
    }
  }

  /// Hapus foto profil pengguna (`DELETE /api/profile/avatar`).
  static Future<ApiResult> deleteAvatar() async {
    try {
      final response = await HttpClient.delete('/profile/avatar');
      final body = _decodeMap(response.body);
      final payload = body['data'] is Map<String, dynamic>
          ? body['data'] as Map<String, dynamic>
          : null;

      if (response.statusCode == 200) {
        return ApiResult(
          success: true,
          message: body['message']?.toString() ?? 'Foto profil berhasil dihapus.',
          data: payload,
          statusCode: response.statusCode,
        );
      }

      return ApiResult(
        success: false,
        message: _extractErrorMessage(body, 'Gagal menghapus foto profil.'),
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error Delete Avatar: $e');
      return const ApiResult(
        success: false,
        message: 'Gagal terhubung ke server.',
        statusCode: 500,
      );
    }
  }

  /// Ambil katalog obat publik secara paginated (mendukung lazy loading).
  /// Mengembalikan `null` jika request gagal (berbeda dengan hasil kosong valid).
  static Future<PaginatedMedicines?> getMedicinesPage({
    String? search,
    int? kategoriId,
    int page = 1,
    int perPage = 12,
  }) async {
    try {
      final queryParams = <String, String>{
        'page': page.toString(),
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
        Map<String, dynamic>? pagination;
        if (dataNode is Map<String, dynamic>) {
          rawList = (dataNode['data'] as List<dynamic>?) ?? [];
          if (dataNode['pagination'] is Map<String, dynamic>) {
            pagination = dataNode['pagination'] as Map<String, dynamic>;
          }
        } else if (dataNode is List<dynamic>) {
          rawList = dataNode;
        } else {
          rawList = [];
        }

        final items = rawList
            .whereType<Map<String, dynamic>>()
            .map(Medicine.fromJson)
            .toList();

        final currentPage =
            int.tryParse(pagination?['current_page']?.toString() ?? '') ?? page;
        final lastPage =
            int.tryParse(pagination?['last_page']?.toString() ?? '') ??
                currentPage;
        final total =
            int.tryParse(pagination?['total']?.toString() ?? '') ?? items.length;

        return PaginatedMedicines(
          items: items,
          currentPage: currentPage,
          lastPage: lastPage,
          total: total,
        );
      }
      return null;
    } catch (e) {
      debugPrint('Error Fetch Medicines Page: $e');
      return null;
    }
  }

  /// Ambil daftar obat publik dengan filter opsional.
  static Future<List<Medicine>> getMedicines({
    String? search,
    int? kategoriId,
    int perPage = 50,
  }) async {
    final result = await getMedicinesPage(
      search: search,
      kategoriId: kategoriId,
      page: 1,
      perPage: perPage,
    );
    return result?.items ?? [];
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

  // ── Notification ──────────────────────────────────────────────────────

  /// Ambil semua notifikasi user (`GET /api/notifications`).
  static Future<List<NotificationItem>> getNotifications() async {
    try {
      final response = await HttpClient.get('/notifications');

      if (response.statusCode == 200) {
        final body = _decodeMap(response.body);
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
            .map(NotificationItem.fromJson)
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('Error Fetch Notifications: $e');
      return [];
    }
  }

  /// Ambil jumlah notifikasi belum dibaca (`GET /api/notifications/unread-count`).
  static Future<int> getUnreadNotificationCount() async {
    try {
      final response = await HttpClient.get('/notifications/unread-count');

      if (response.statusCode == 200) {
        final body = _decodeMap(response.body);
        final dynamic dataNode = body['data'];
        final dynamic count = dataNode is Map<String, dynamic>
            ? dataNode['unread_count']
            : body['unread_count'];
        return int.tryParse(count?.toString() ?? '0') ?? 0;
      }
      return 0;
    } catch (e) {
      debugPrint('Error Fetch Unread Count: $e');
      return 0;
    }
  }

  /// Tandai notifikasi sebagai sudah dibaca (`PATCH /api/notifications/{id}/read`).
  static Future<bool> markNotificationAsRead(String id) async {
    try {
      final response = await HttpClient.patch('/notifications/$id/read');
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Error Mark as Read: $e');
      return false;
    }
  }

  // ── Order & 2-Stage Checkout ──────────────────────────────────────────

  /// Ambil semua pesanan pembeli yang sedang login (`GET /api/orders`).
  static Future<List<Order>> getOrders() async {
    try {
      final response = await HttpClient.get(
        '/orders',
        queryParams: {'per_page': '50'},
      );

      if (response.statusCode == 200) {
        final body = _decodeMap(response.body);
        final dynamic dataNode = body['data'];
        final List<dynamic> rawList;
        if (dataNode is List<dynamic>) {
          rawList = dataNode;
        } else if (dataNode is Map<String, dynamic>) {
          rawList = (dataNode['data'] as List<dynamic>?) ?? [];
        } else {
          rawList = [];
        }
        return rawList
            .whereType<Map<String, dynamic>>()
            .map(Order.fromJson)
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('Error Fetch Orders: $e');
      return [];
    }
  }

  /// Tahap 1 Checkout: Buat order mobile (`POST /api/orders`).
  static Future<ApiResult> createOrder({
    required List<Map<String, dynamic>> items,
    required String metodePembayaran,
    int? resepId,
    List<int>? resepIds,
  }) async {
    try {
      final normalizedResepIds = (resepIds ?? const <int>[])
          .where((id) => id > 0)
          .toSet()
          .toList();
      final effectiveResepId = resepId ??
          (normalizedResepIds.isNotEmpty ? normalizedResepIds.first : null);

      final response = await HttpClient.postJson(
        '/orders',
        body: {
          'items': items,
          'metode_pembayaran': metodePembayaran,
          'order_source': 'mobile',
          if (effectiveResepId != null) 'resep_id': effectiveResepId,
          if (normalizedResepIds.isNotEmpty) 'resep_ids': normalizedResepIds,
        },
      );

      final body = _decodeMap(response.body);
      final payload = body['data'] is Map<String, dynamic>
          ? body['data'] as Map<String, dynamic>
          : null;

      if (response.statusCode == 200 || response.statusCode == 201) {
        return ApiResult(
          success: true,
          message: body['message']?.toString() ?? 'Order berhasil dibuat.',
          data: payload,
          statusCode: response.statusCode,
        );
      }

      return ApiResult(
        success: false,
        message: _extractErrorMessage(
          body,
          'Gagal membuat pesanan. Periksa kembali item atau resep Anda.',
        ),
        data: payload,
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error Create Order: $e');
      return const ApiResult(
        success: false,
        message: 'Gagal terhubung ke server.',
        statusCode: 500,
      );
    }
  }

  /// Tahap 2 Checkout (Midtrans): Inisiasi Snap Token (`POST /api/orders/{id}/pay`).
  static Future<ApiResult> payOrderMidtrans(int orderId) async {
    try {
      final response = await HttpClient.post('/orders/$orderId/pay');
      final body = _decodeMap(response.body);
      final payload = body['data'] is Map<String, dynamic>
          ? body['data'] as Map<String, dynamic>
          : null;

      if (response.statusCode == 200) {
        return ApiResult(
          success: true,
          message: body['message']?.toString() ??
              'Token pembayaran Midtrans berhasil dibuat.',
          data: payload,
          statusCode: response.statusCode,
        );
      }

      return ApiResult(
        success: false,
        message: _extractErrorMessage(
          body,
          'Gagal membuat token pembayaran Midtrans.',
        ),
        data: payload,
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error Pay Order Midtrans: $e');
      return const ApiResult(
        success: false,
        message: 'Gagal terhubung ke server.',
        statusCode: 500,
      );
    }
  }

  /// Batalkan Mobile Order yang masih berstatus `diproses` (`POST /api/orders/{id}/cancel`).
  static Future<ApiResult> cancelOrder(int orderId) async {
    try {
      final response = await HttpClient.post('/orders/$orderId/cancel');
      final body = _decodeMap(response.body);
      final payload = body['data'] is Map<String, dynamic>
          ? body['data'] as Map<String, dynamic>
          : null;

      if (response.statusCode == 200) {
        return ApiResult(
          success: true,
          message: body['message']?.toString() ?? 'Order berhasil dibatalkan.',
          data: payload,
          statusCode: response.statusCode,
        );
      }

      return ApiResult(
        success: false,
        message: _extractErrorMessage(body, 'Order tidak dapat dibatalkan.'),
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error Cancel Order: $e');
      return const ApiResult(
        success: false,
        message: 'Gagal terhubung ke server.',
        statusCode: 500,
      );
    }
  }

  // ── Prescription ──────────────────────────────────────────────────────

  /// Upload foto resep dokter (`POST /api/resep`, field multipart `foto_resep` + `obat_id`).
  /// Mendukung upload berbasis bytes (Android, iOS, & Flutter Web) maupun path file.
  /// Mengembalikan `ApiResult` dengan `data['id']` (`resep_id`) jika berhasil.
  static Future<ApiResult> uploadPrescription({
    List<int>? bytes,
    String? filename,
    String? filePath,
    int? obatId,
    int? orderId,
  }) async {
    try {
      final fields = <String, String>{};
      if (obatId != null) {
        fields['obat_id'] = obatId.toString();
      }
      if (orderId != null) {
        fields['order_id'] = orderId.toString();
      }
      final effectiveFields = fields.isNotEmpty ? fields : null;

      final response = (bytes != null && filename != null)
          ? await HttpClient.uploadBytes(
              '/resep',
              fileField: 'foto_resep',
              bytes: bytes,
              filename: filename,
              fields: effectiveFields,
            )
          : await HttpClient.uploadFile(
              '/resep',
              fileField: 'foto_resep',
              filePath: filePath!,
              fields: effectiveFields,
            );

      final body = _decodeMap(response.body);
      final payload = body['data'] is Map<String, dynamic>
          ? body['data'] as Map<String, dynamic>
          : body;

      if (response.statusCode == 200 || response.statusCode == 201) {
        return ApiResult(
          success: true,
          message: body['message']?.toString() ??
              'Resep berhasil dikirim dan menunggu validasi staf.',
          data: payload,
          statusCode: response.statusCode,
        );
      }

      return ApiResult(
        success: false,
        message: _extractErrorMessage(body, 'Gagal mengunggah foto resep.'),
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error Upload Prescription: $e');
      return const ApiResult(
        success: false,
        message: 'Gagal terhubung ke server.',
        statusCode: 500,
      );
    }
  }

  /// Ambil daftar resep milik pembeli (`GET /api/resep`).
  static Future<List<ResepItem>> getReseps({
    int? obatId,
    String? status,
  }) async {
    try {
      final queryParams = <String, String>{'per_page': '100'};
      if (obatId != null) {
        queryParams['obat_id'] = obatId.toString();
      }
      if (status != null && status.isNotEmpty) {
        queryParams['status'] = status;
      }

      final response = await HttpClient.get('/resep', queryParams: queryParams);

      if (response.statusCode == 200) {
        final body = _decodeMap(response.body);
        final dynamic dataNode = body['data'];
        final List<dynamic> rawList;
        if (dataNode is List<dynamic>) {
          rawList = dataNode;
        } else if (dataNode is Map<String, dynamic>) {
          rawList = (dataNode['data'] as List<dynamic>?) ?? [];
        } else {
          rawList = [];
        }
        return rawList
            .whereType<Map<String, dynamic>>()
            .map(ResepItem.fromJson)
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('Error Fetch Reseps: $e');
      return [];
    }
  }

  /// Ambil detail satu resep milik pembeli dari Backend (`GET /api/resep/{id}`).
  /// Digunakan untuk verifikasi status persetujuan terbaru sebelum membuka kunci produk.
  static Future<ResepItem?> getResepById(int resepId) async {
    try {
      final response = await HttpClient.get('/resep/$resepId');
      if (response.statusCode == 200) {
        final body = _decodeMap(response.body);
        final dynamic dataNode = body['data'];
        if (dataNode is Map<String, dynamic>) {
          return ResepItem.fromJson(dataNode);
        }
      }
      return null;
    } catch (e) {
      debugPrint('Error Fetch Resep Detail: $e');
      return null;
    }
  }

  // ── AI Assistant & Recommendations (Fase 7) ───────────────────────────

  /// Kirim pesan ke Mediva AI Assistant (`POST /api/ai/chat`).
  static Future<ApiResult> sendAiChat({
    required String message,
    List<Map<String, String>> history = const [],
  }) async {
    try {
      final response = await HttpClient.postJson(
        '/ai/chat',
        body: {
          'message': message,
          if (history.isNotEmpty) 'history': history,
        },
      );

      final body = _decodeMap(response.body);
      final payload = body['data'] is Map<String, dynamic>
          ? body['data'] as Map<String, dynamic>
          : null;

      if (response.statusCode == 200 && payload != null) {
        return ApiResult(
          success: true,
          message: body['message']?.toString() ?? 'Berhasil',
          data: payload,
          statusCode: response.statusCode,
        );
      }

      return ApiResult(
        success: false,
        message: _extractErrorMessage(
          body,
          'Layanan Mediva AI Assistant sedang tidak tersedia.',
        ),
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('Error AI Chat: $e');
      return const ApiResult(
        success: false,
        message: 'Gagal terhubung ke layanan Mediva AI.',
        statusCode: 500,
      );
    }
  }

  /// Ambil rekomendasi obat cerdas (`GET /api/katalog/rekomendasi`).
  static Future<List<Medicine>> getRecommendations({
    int limit = 10,
    int? obatId,
  }) async {
    try {
      final queryParams = <String, String>{'limit': limit.toString()};
      if (obatId != null) {
        queryParams['obat_id'] = obatId.toString();
      }

      final response = await HttpClient.get(
        '/katalog/rekomendasi',
        authenticated: true,
        queryParams: queryParams,
      );

      if (response.statusCode == 200) {
        final body = _decodeMap(response.body);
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
      debugPrint('Error Fetch Recommendations: $e');
      return [];
    }
  }
}
