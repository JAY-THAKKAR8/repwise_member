import '../../../staff_api_client.dart';

/// Membership/PT plans — admin.ts /plans.
class PlansRepository {
  const PlansRepository();

  Future<List<dynamic>> fetchList() async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/plans');
    return (r['items'] as List?) ?? [];
  }

  Future<void> delete(String id) => StaffApiClient.instance.delete('/plans/$id');
}
