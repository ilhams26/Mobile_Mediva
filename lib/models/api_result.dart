/// Representasi hasil umum pemanggilan API untuk operasi tulis/auth.
class ApiResult {
  final bool success;
  final String message;
  final Map<String, dynamic>? data;
  final int statusCode;

  const ApiResult({
    required this.success,
    required this.message,
    this.data,
    required this.statusCode,
  });
}
