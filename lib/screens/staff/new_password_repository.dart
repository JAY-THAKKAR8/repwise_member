import '../../staff_api_client.dart';

/// POST /auth/reset — the reset link the email sends is a plain https:// URL
/// with a token; this app has no deep-link handler wired up yet, so the token
/// is entered by hand (copy-paste from the email) rather than opened directly.
class NewPasswordRepository {
  const NewPasswordRepository();

  Future<void> reset({required String token, required String password}) => StaffApiClient.instance.post('/auth/reset', {'token': token, 'password': password});
}
