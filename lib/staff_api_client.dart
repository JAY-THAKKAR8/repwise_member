import 'package:dio/dio.dart';
import 'auth_store.dart';
import 'core/api_error.dart';
import 'core/app_config.dart';
import 'screens/staff/staff_session.dart';

/// Talks to the gym staff/admin side of the same backend (role: owner/manager/
/// receptionist/trainer), mounted directly off /api/* — see apps/api/src/routes/auth.ts
/// and apps/api/src/lib/http.ts. Unlike the member client, this uses a bearer token
/// instead of a cookie jar: http.ts's requireAuth explicitly accepts
/// `Authorization: Bearer <token>` as a non-browser-friendly alternative to the
/// rw_session cookie, which avoids reimplementing cookie-jar/CORS behavior twice.
class StaffApiClient {
  StaffApiClient._();
  static final StaffApiClient instance = StaffApiClient._();

  late final Dio _dio;
  bool _ready = false;

  void _ensureReady() {
    if (_ready) return;
    _dio = Dio(BaseOptions(
      baseUrl: '${AppConfig.baseUrl}/api',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      validateStatus: (_) => true,
    ));
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await AuthStore.instance.readStaffToken();
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        final branchId = StaffSession.instance.selectedBranchId.value;
        if (branchId != null) options.headers['X-Branch-Id'] = branchId;
        handler.next(options);
      },
    ));
    _ready = true;
  }

  Future<T> _unwrap<T>(Response res) async {
    if (res.statusCode == 401) {
      await AuthStore.instance.clearStaffToken();
      StaffSession.instance.clear();
    }
    return unwrapResponse<T>(res);
  }

  Future<T> get<T>(String path, {Map<String, dynamic>? query}) async {
    _ensureReady();
    final res = await guardDio(() => _dio.get(path, queryParameters: query));
    return _unwrap<T>(res);
  }

  Future<T> post<T>(String path, [Map<String, dynamic>? body, Map<String, dynamic>? headers]) async {
    _ensureReady();
    final res = await guardDio(() => _dio.post(path, data: body, options: headers != null ? Options(headers: headers) : null));
    return _unwrap<T>(res);
  }

  Future<T> patch<T>(String path, [Map<String, dynamic>? body]) async {
    _ensureReady();
    final res = await guardDio(() => _dio.patch(path, data: body));
    return _unwrap<T>(res);
  }

  Future<T> delete<T>(String path) async {
    _ensureReady();
    final res = await guardDio(() => _dio.delete(path));
    return _unwrap<T>(res);
  }

  /// For server-generated files (Excel reports, PDFs) — the staff client is
  /// bearer-token-based, so a plain browser-opened URL can't carry auth; the
  /// caller downloads bytes here and saves/shares them instead.
  Future<List<int>> getBytes(String path, {Map<String, dynamic>? query}) async {
    _ensureReady();
    final res = await guardDio(() => _dio.get<List<int>>(path, queryParameters: query, options: Options(responseType: ResponseType.bytes)));
    if (res.statusCode != null && res.statusCode! >= 200 && res.statusCode! < 300) return res.data!;
    throw ApiError('error', 'Could not download file.');
  }
}
