import '../../auth_store.dart';
import '../../core/app_config.dart';
import '../../staff_api_client.dart';
import 'staff_session.dart';

/// Email + password (+ TOTP code) sign-in for gym staff — a different backend
/// auth system than member phone+PIN login. See apps/api/src/routes/auth.ts.
class StaffLoginRepository {
  const StaffLoginRepository();

  Future<Map<String, dynamic>> login({required String email, required String password, required bool remember, String? code}) async {
    final body = <String, dynamic>{'email': email, 'password': password, 'remember': remember};
    if (code != null) body['code'] = code;
    final headers = AppConfig.mobileAppKey.isNotEmpty ? {'X-Mobile-App-Key': AppConfig.mobileAppKey} : null;
    return StaffApiClient.instance.post<Map<String, dynamic>>('/auth/login', body, headers);
  }

  Future<void> completeSession(String token) async {
    await AuthStore.instance.saveStaffToken(token);
    await AuthStore.instance.saveLastRole('staff');
    final me = await StaffApiClient.instance.get<Map<String, dynamic>>('/auth/me');
    StaffSession.instance.hydrate(me);
  }

  Future<void> saveSetupToken(String token) => AuthStore.instance.saveStaffToken(token);
}
