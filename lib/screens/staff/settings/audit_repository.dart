import '../../../staff_api_client.dart';

/// Audit log — admin.ts /audit.
class AuditRepository {
  const AuditRepository();

  Future<List<dynamic>> fetchList({String? from, String? to}) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/audit', query: {if (from != null) 'from': from, if (to != null) 'to': to});
    return (r['items'] as List?) ?? [];
  }
}
