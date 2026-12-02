import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'auth_store.dart';
import 'core/api_error.dart';
import 'core/app_config.dart';
import 'main.dart';
import 'screens/login_screen.dart';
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
        // allBranches() below sets this to skip branch scoping for one call
        // (e.g. Reports' "All branches" toggle) — the backend's resolveBranch
        // reads a query ?branchId= first, header second, so simply adding an
        // empty query param isn't enough; the header must not be sent at all.
        final branchId = StaffSession.instance.selectedBranchId.value;
        if (branchId != null && options.extra['noBranchHeader'] != true) options.headers['X-Branch-Id'] = branchId;
        handler.next(options);
      },
    ));
    _ready = true;
  }

  Future<T> _unwrap<T>(Response res) async {
    if (res.statusCode == 401) {
      // Only an *authenticated* request going stale (session expired/revoked
      // elsewhere) should bounce the user to login — a 401 on the login
      // screen's own /auth/login attempt (wrong password) is expected and
      // must not trigger a redirect away from that same screen.
      final hadToken = await AuthStore.instance.readStaffToken() != null;
      await AuthStore.instance.clearStaffToken();
      StaffSession.instance.clear();
      if (hadToken) {
        final nav = rootNavigatorKey.currentState;
        if (nav != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            nav.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
          });
        }
      }
    }
    return unwrapResponse<T>(res);
  }

  Future<T> get<T>(String path, {Map<String, dynamic>? query, bool allBranches = false}) async {
    _ensureReady();
    // GET is idempotent, so a couple of retries with backoff on a transient
    // network blip (gym wifi dropping for a second) is safe; writes below
    // are not retried since a timeout doesn't tell us whether the server
    // already applied them.
    final opts = allBranches ? Options(extra: {'noBranchHeader': true}) : null;
    final mergedQuery = allBranches ? {...?query, 'branchId': ''} : query;
    final res = await _withRetry(() => guardDio(() => _dio.get(path, queryParameters: mergedQuery, options: opts)));
    return _unwrap<T>(res);
  }

  Future<Response> _withRetry(Future<Response> Function() call, {int attempts = 3}) async {
    for (var attempt = 1; ; attempt++) {
      try {
        return await call();
      } on ApiError catch (e) {
        if (e.code != 'network_error' || attempt >= attempts) rethrow;
        await Future.delayed(Duration(milliseconds: 300 * attempt));
      }
    }
  }

  Future<T> post<T>(String path, [Map<String, dynamic>? body, Map<String, dynamic>? headers, Duration? timeout]) async {
    _ensureReady();
    final opts = (headers != null || timeout != null) ? Options(headers: headers, sendTimeout: timeout, receiveTimeout: timeout) : null;
    final res = await guardDio(() => _dio.post(path, data: body, options: opts));
    return _unwrap<T>(res);
  }

  Future<T> patch<T>(String path, [Map<String, dynamic>? body]) async {
    _ensureReady();
    final res = await guardDio(() => _dio.patch(path, data: body));
    return _unwrap<T>(res);
  }

  Future<T> put<T>(String path, [Map<String, dynamic>? body]) async {
    _ensureReady();
    final res = await guardDio(() => _dio.put(path, data: body));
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
