import '../../../staff_api_client.dart';

/// New member admission — members.ts POST /members carries the whole thing
/// (profile + optional plan sale + payment) in one transaction.
class AdmissionRepository {
  const AdmissionRepository();

  Future<List<dynamic>> fetchActivePlans() async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/plans');
    return ((r['items'] as List?) ?? []).where((p) => (p as Map)['active'] != false).toList();
  }

  Future<Map<String, dynamic>> createMember(Map<String, dynamic> body) async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/members', body);
    return (r['member'] as Map).cast<String, dynamic>();
  }
}
