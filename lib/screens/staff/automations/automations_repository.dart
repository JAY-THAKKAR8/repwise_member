import '../../../staff_api_client.dart';

/// Auto-send rules + message outbox — apps/api/src/routes/admin.ts /automations, /messages.
class AutomationsRepository {
  const AutomationsRepository();

  Future<Map<String, dynamic>> fetchRules() => StaffApiClient.instance.get<Map<String, dynamic>>('/automations');

  Future<int> runNow() async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/automations/run');
    return (r['queued'] as num?)?.toInt() ?? 0;
  }

  Future<void> toggleRule(String key, bool enabled) => StaffApiClient.instance.patch('/automations/$key', {'enabled': enabled});

  Future<List<dynamic>> fetchMessages(String status) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/messages', query: {'status': status});
    return (r['items'] as List?) ?? [];
  }

  Future<void> actOnMessage(String id, String status) => StaffApiClient.instance.post('/messages/$id', {'status': status});
}
