import '../../../staff_api_client.dart';

/// Change password / 2FA off / sign-out-everywhere — auth.ts, self-service, no gym permission gate.
class SecurityRepository {
  const SecurityRepository();

  Future<String?> changePassword(String current, String next) async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/auth/change-password', {'current': current, 'next': next});
    return r['token'] as String?;
  }

  Future<void> disable2fa(String password) => StaffApiClient.instance.post('/auth/2fa/disable', {'password': password});

  Future<void> logoutAll() => StaffApiClient.instance.post('/auth/logout-all');
}
