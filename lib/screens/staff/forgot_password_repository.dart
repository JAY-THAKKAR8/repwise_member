import '../../staff_api_client.dart';

/// POST /auth/forgot — emails a reset link. Response is deliberately generic
/// either way (no email enumeration).
class ForgotPasswordRepository {
  const ForgotPasswordRepository();

  Future<void> sendResetLink(String email) => StaffApiClient.instance.post('/auth/forgot', {'email': email});
}
