import '../../../staff_api_client.dart';

/// Sell/renew a plan against an existing member (POST /members/:id/memberships).
class RenewPlanRepository {
  const RenewPlanRepository();

  Future<List<dynamic>> fetchActivePlans() async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/plans');
    return ((r['items'] as List?) ?? []).where((p) => (p as Map)['active'] != false).toList();
  }

  Future<void> renew(String memberId, Map<String, dynamic> body) => StaffApiClient.instance.post('/members/$memberId/memberships', body);
}
