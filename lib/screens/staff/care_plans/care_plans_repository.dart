import '../../../staff_api_client.dart';

/// Diet/workout plans (free-text template, assignable to members) —
/// apps/api/src/routes/care-plans.ts. Not branch-scoped: a plan can be
/// assigned to any member at any branch.
class CarePlansRepository {
  const CarePlansRepository();

  Future<List<dynamic>> fetchList(String kind) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/care-plans', query: {'kind': kind});
    return (r['items'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> fetchOne(String id) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/care-plans/$id');
    return (r['item'] as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> create(String kind, String name, String content) async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/care-plans', {'kind': kind, 'name': name, 'content': content});
    return (r['item'] as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> update(String id, {String? name, String? content}) async {
    final r = await StaffApiClient.instance.patch<Map<String, dynamic>>('/care-plans/$id', {if (name != null) 'name': name, if (content != null) 'content': content});
    return (r['item'] as Map).cast<String, dynamic>();
  }

  Future<void> delete(String id) => StaffApiClient.instance.delete('/care-plans/$id');

  Future<Map<String, dynamic>> duplicate(String id) async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/care-plans/$id/duplicate');
    return (r['item'] as Map).cast<String, dynamic>();
  }

  Future<void> assign(String id, List<String> memberIds) => StaffApiClient.instance.put('/care-plans/$id/assign', {'memberIds': memberIds});

  Future<List<dynamic>> searchMembers(String q) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/members/search', query: {'q': q.trim()});
    return (r['items'] as List?) ?? [];
  }
}
