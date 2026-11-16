import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persists the staff bearer token and which role (member/staff) last signed in
/// successfully, so `_SplashGate` can check the likely session first.
class AuthStore {
  AuthStore._();
  static final AuthStore instance = AuthStore._();

  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'staff_token';
  static const _lastRoleKey = 'last_role';

  Future<String?> readStaffToken() => _storage.read(key: _tokenKey);

  Future<void> saveStaffToken(String token) => _storage.write(key: _tokenKey, value: token);

  Future<void> clearStaffToken() => _storage.delete(key: _tokenKey);

  Future<String?> readLastRole() => _storage.read(key: _lastRoleKey);

  Future<void> saveLastRole(String role) => _storage.write(key: _lastRoleKey, value: role);
}
