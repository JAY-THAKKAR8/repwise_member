import 'package:dio/dio.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:path_provider/path_provider.dart';
import 'core/api_error.dart';
import 'core/app_config.dart';

export 'core/api_error.dart' show ApiError;

/// Talks to the same backend as the web portal, same cookie-based session
/// (rw_member_session, scoped to /api/member — see apps/api/src/lib/member-auth.ts).
/// Dio + a persisted cookie jar does what the browser does automatically.
class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  late final Dio _dio;
  PersistCookieJar? _jar;
  bool _ready = false;

  Future<void> _ensureReady() async {
    if (_ready) return;
    final dir = await getApplicationSupportDirectory();
    _jar = PersistCookieJar(storage: FileStorage('${dir.path}/.cookies'));
    _dio = Dio(BaseOptions(
      baseUrl: '${AppConfig.baseUrl}/api',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      validateStatus: (_) => true,
    ));
    _dio.interceptors.add(CookieManager(_jar!));
    _ready = true;
  }

  Future<T> get<T>(String path, {Map<String, dynamic>? query}) async {
    await _ensureReady();
    final res = await guardDio(() => _dio.get('/member$path', queryParameters: query));
    return unwrapResponse<T>(res);
  }

  Future<T> post<T>(String path, [Map<String, dynamic>? body]) async {
    await _ensureReady();
    final res = await guardDio(() => _dio.post('/member$path', data: body));
    return unwrapResponse<T>(res);
  }

  Future<T> patch<T>(String path, [Map<String, dynamic>? body]) async {
    await _ensureReady();
    final res = await guardDio(() => _dio.patch('/member$path', data: body));
    return unwrapResponse<T>(res);
  }

  /// Local file path to a downloaded invoice PDF's bytes (caller saves/opens it).
  Future<List<int>> getBytes(String path) async {
    await _ensureReady();
    final res = await guardDio(() => _dio.get<List<int>>('/member$path', options: Options(responseType: ResponseType.bytes, validateStatus: (_) => true)));
    if (res.statusCode != null && res.statusCode! >= 200 && res.statusCode! < 300) return res.data!;
    throw ApiError('error', 'Could not download file.');
  }

  Future<void> clearSession() async {
    await _ensureReady();
    await _jar!.deleteAll();
  }

  /// Cookies this client holds for [uri] — used to hand the signed-in member session's
  /// rw_member_session cookie to the embedded live-view WebView (same JWT, same backend,
  /// just presented on the web app's own origin instead of the API's).
  Future<List<Cookie>> cookiesFor(Uri uri) async {
    await _ensureReady();
    return _jar!.loadForRequest(uri);
  }
}
