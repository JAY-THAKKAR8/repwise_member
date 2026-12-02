import '../../../staff_api_client.dart';

/// Group-fitness class scheduling — apps/api/src/routes/classes.ts. Not
/// branch-scoped per class row returned (the list endpoint itself is branch
/// scoped via resolveBranch(), same as everything else through StaffApiClient).
class ClassesRepository {
  const ClassesRepository();

  Future<List<dynamic>> fetchList() async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/classes');
    return (r['items'] as List?) ?? [];
  }

  /// Web fetches the full staff list and filters to role == 'trainer'
  /// client-side (no dedicated trainers endpoint) — same here.
  Future<List<dynamic>> fetchTrainers() async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/staff');
    final items = (r['items'] as List?) ?? [];
    return items.where((s) => (s as Map)['role'] == 'trainer').toList();
  }

  /// Create-only: bulk-creates one occurrence per day in [days], each with
  /// its own trainer/roster afterwards — mirrors the web create flow exactly.
  Future<void> create(Map<String, dynamic> shared, List<int> days) => StaffApiClient.instance.post('/classes', {...shared, 'days': days});

  Future<void> update(String id, Map<String, dynamic> body) => StaffApiClient.instance.patch('/classes/$id', body);

  Future<void> delete(String id) => StaffApiClient.instance.delete('/classes/$id');

  Future<({int price, List<dynamic> items})> fetchBilling(String id) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/classes/$id/billing');
    return (price: (r['price'] as num?)?.toInt() ?? 0, items: (r['items'] as List?) ?? []);
  }

  Future<Map<String, dynamic>> enroll(String id, String memberId) => StaffApiClient.instance.post<Map<String, dynamic>>('/classes/$id/enroll', {'memberId': memberId});

  Future<Map<String, dynamic>> charge(String id, String memberId) => StaffApiClient.instance.post<Map<String, dynamic>>('/classes/$id/charge/$memberId');

  Future<void> unenroll(String id, String memberId) => StaffApiClient.instance.delete('/classes/$id/enroll/$memberId');

  Future<List<dynamic>> searchMembers(String q) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/members/search', query: {'q': q.trim()});
    return (r['items'] as List?) ?? [];
  }
}
