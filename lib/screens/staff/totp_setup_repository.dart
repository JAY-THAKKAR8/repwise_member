import '../../auth_store.dart';
import '../../staff_api_client.dart';
import 'staff_session.dart';

/// Shown once a staff user's no-2FA grace period has ended (apps/api's
/// TWOFA_GRACE_DAYS). This app does NOT generate codes itself, since the point
/// of 2FA is a code from a *separate* device/app (Google Authenticator, Authy, etc).
class TotpSetupRepository {
  const TotpSetupRepository();

  Future<String?> fetchSecret() async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/auth/2fa/setup');
    return r['secret'] as String?;
  }

  Future<void> enable(String code) async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/auth/2fa/enable', {'code': code});
    final token = r['token'] as String?;
    if (token != null) await AuthStore.instance.saveStaffToken(token);
    final me = await StaffApiClient.instance.get<Map<String, dynamic>>('/auth/me');
    StaffSession.instance.hydrate(me);
  }
}
