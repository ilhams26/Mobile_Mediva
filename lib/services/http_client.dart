import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';

class HttpClient {
  HttpClient._();

  static Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(ApiConfig.tokenKey);
  }

  /// Menyimpan Laravel Sanctum Bearer Token setelah login atau verifikasi OTP berhasil.
  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(ApiConfig.tokenKey, token);
  }

  static Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(ApiConfig.tokenKey);
  }

  /// Membangun header standar dengan opsional autentikasi.
  static Future<Map<String, String>> _buildHeaders({
    bool authenticated = true,
    bool jsonContent = false,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'ngrok-skip-browser-warning': 'true',
    };

    if (jsonContent) {
      headers['Content-Type'] = 'application/json';
    }

    if (authenticated) {
      final token = await _getToken();
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    return headers;
  }

  /// [endpoint] path relatif terhadap baseUrl (contoh: `/profile`, `/katalog/obats`).
  /// [authenticated] jika `true`, Laravel Sanctum Bearer Token akan disertakan.
  /// [queryParams] parameter query opsional.
  static Future<http.Response> get(
    String endpoint, {
    bool authenticated = true,
    Map<String, String>? queryParams,
  }) async {
    final uri = Uri.parse(
      '${ApiConfig.baseUrl}$endpoint',
    ).replace(queryParameters: queryParams);
    final headers = await _buildHeaders(authenticated: authenticated);
    return http.get(uri, headers: headers);
  }

  /// HTTP POST request dengan body form-data.
  static Future<http.Response> post(
    String endpoint, {
    bool authenticated = true,
    Map<String, String>? body,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
    final headers = await _buildHeaders(authenticated: authenticated);
    return http.post(uri, headers: headers, body: body);
  }

  /// HTTP POST request dengan body JSON.
  static Future<http.Response> postJson(
    String endpoint, {
    bool authenticated = true,
    required Map<String, dynamic> body,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
    final headers = await _buildHeaders(
      authenticated: authenticated,
      jsonContent: true,
    );
    return http.post(uri, headers: headers, body: json.encode(body));
  }

  /// HTTP PUT request dengan body form-data.
  static Future<http.Response> put(
    String endpoint, {
    bool authenticated = true,
    Map<String, String>? body,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
    final headers = await _buildHeaders(authenticated: authenticated);
    return http.put(uri, headers: headers, body: body);
  }

  /// HTTP PUT request dengan body JSON.
  static Future<http.Response> putJson(
    String endpoint, {
    bool authenticated = true,
    required Map<String, dynamic> body,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
    final headers = await _buildHeaders(
      authenticated: authenticated,
      jsonContent: true,
    );
    return http.put(uri, headers: headers, body: json.encode(body));
  }

  /// HTTP PATCH request.
  static Future<http.Response> patch(
    String endpoint, {
    bool authenticated = true,
    Map<String, String>? body,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
    final headers = await _buildHeaders(authenticated: authenticated);
    return http.patch(uri, headers: headers, body: body);
  }

  /// HTTP DELETE request.
  static Future<http.Response> delete(
    String endpoint, {
    bool authenticated = true,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
    final headers = await _buildHeaders(authenticated: authenticated);
    return http.delete(uri, headers: headers);
  }

  /// HTTP Multipart POST untuk upload file berbasis path (mobile/desktop).
  static Future<http.Response> uploadFile(
    String endpoint, {
    required String fileField,
    required String filePath,
    Map<String, String>? fields,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
    final token = await _getToken();

    final request = http.MultipartRequest('POST', uri);
    request.headers['Accept'] = 'application/json';
    request.headers['ngrok-skip-browser-warning'] = 'true';
    if (token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }

    if (fields != null) {
      request.fields.addAll(fields);
    }

    request.files.add(await http.MultipartFile.fromPath(fileField, filePath));

    final streamedResponse = await request.send();
    return http.Response.fromStream(streamedResponse);
  }

  /// HTTP Multipart POST untuk upload file berbasis bytes (mendukung Android, iOS, & Web).
  static Future<http.Response> uploadBytes(
    String endpoint, {
    required String fileField,
    required List<int> bytes,
    required String filename,
    Map<String, String>? fields,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
    final token = await _getToken();

    final request = http.MultipartRequest('POST', uri);
    request.headers['Accept'] = 'application/json';
    request.headers['ngrok-skip-browser-warning'] = 'true';
    if (token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }

    if (fields != null) {
      request.fields.addAll(fields);
    }

    request.files.add(
      http.MultipartFile.fromBytes(fileField, bytes, filename: filename),
    );

    final streamedResponse = await request.send();
    return http.Response.fromStream(streamedResponse);
  }
}
