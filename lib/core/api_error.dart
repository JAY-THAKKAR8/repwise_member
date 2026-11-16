import 'package:dio/dio.dart';

/// Thrown on any non-2xx API response. Mirrors the web app's ApiError
/// (apps/web/src/lib/api.ts) — { code, message } from the server's error envelope.
class ApiError implements Exception {
  final String code;
  final String message;
  /// Any extra fields the server merged into the error envelope (e.g. a restricted
  /// setup-session token — see apps/api/src/lib/http.ts's HttpError.data).
  final Map<String, dynamic> data;
  ApiError(this.code, this.message, [this.data = const {}]);

  @override
  String toString() => message;
}

/// Shared by every client: runs a Dio call and turns a connection failure (server
/// unreachable, DNS, timeout) into a friendly [ApiError] instead of letting the raw
/// [DioException] escape uncaught — without this, a dead/unreachable API server made
/// the UI hang on its loading spinner for the full timeout and then crash silently.
Future<Response> guardDio(Future<Response> Function() call) async {
  try {
    return await call();
  } on DioException catch (e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        throw ApiError('network_error', 'Could not reach the server. Check your connection and try again.');
      default:
        throw ApiError('network_error', e.message ?? 'Something went wrong.');
    }
  }
}

/// Shared by every client: unwraps the `{error:{code,message,...}}` envelope on failure.
Future<T> unwrapResponse<T>(Response res) async {
  if (res.statusCode != null && res.statusCode! >= 200 && res.statusCode! < 300) {
    return res.data as T;
  }
  final body = res.data;
  if (body is Map && body['error'] is Map) {
    final err = (body['error'] as Map).cast<String, dynamic>();
    final extra = Map<String, dynamic>.from(err)
      ..remove('code')
      ..remove('message');
    throw ApiError((err['code'] ?? 'error').toString(), (err['message'] ?? 'Something went wrong').toString(), extra);
  }
  throw ApiError('error', 'Something went wrong (${res.statusCode}).');
}
