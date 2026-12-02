import '../api_client.dart';
import '../auth_store.dart';

class GymOption {
  final String gymId;
  final String name;
  final String city;
  GymOption({required this.gymId, required this.name, required this.city});
  factory GymOption.fromJson(Map<String, dynamic> j) => GymOption(gymId: j['gymId'], name: j['name'] ?? '', city: j['city'] ?? '');
}

/// Member phone+PIN sign-in — a different backend auth system than staff
/// email+password login (/api/member/login vs /api/auth/login).
class MemberLoginRepository {
  const MemberLoginRepository();

  Future<List<GymOption>> resolveGym(String phone) async {
    final r = await ApiClient.instance.post<Map<String, dynamic>>('/resolve-gym', {'phone': phone});
    return ((r['gyms'] as List?) ?? []).map((e) => GymOption.fromJson(e)).toList();
  }

  Future<void> login({required String phone, required String gymId, required String pin}) => ApiClient.instance.post('/login', {'phone': phone, 'gymId': gymId, 'pin': pin});

  Future<String?> readLastRole() => AuthStore.instance.readLastRole();
  Future<void> saveLastRole(String role) => AuthStore.instance.saveLastRole(role);
}
