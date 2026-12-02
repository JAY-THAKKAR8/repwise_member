import '../../../staff_api_client.dart';

/// Leads/enquiries — apps/api/src/routes/leads.ts.
class LeadsRepository {
  const LeadsRepository();

  Future<List<dynamic>> fetchList({required String q, String? from, String? to}) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/leads', query: {'q': q, if (from != null) 'from': from, if (to != null) 'to': to});
    return (r['items'] as List?) ?? [];
  }

  Future<List<dynamic>> fetchReferrals() async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/leads/referrals');
    return (r['items'] as List?) ?? [];
  }

  Future<void> updateStage(String leadId, String stage) => StaffApiClient.instance.patch('/leads/$leadId', {'stage': stage});
}
