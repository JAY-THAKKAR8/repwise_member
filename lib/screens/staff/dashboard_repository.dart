import '../../staff_api_client.dart';

/// "Today" dashboard data. apps/api/src/routes/insights.ts GET /insights/dashboard.
class DashboardRepository {
  const DashboardRepository();

  Future<Map<String, dynamic>> fetchDashboard() => StaffApiClient.instance.get<Map<String, dynamic>>('/insights/dashboard');

  /// Ranked drop-off-risk member list — a transparent rule-based score, not a
  /// trained model (see insights.ts's /churn-risk comment).
  Future<List<dynamic>> fetchChurnRisk() => StaffApiClient.instance.get<Map<String, dynamic>>('/insights/churn-risk').then((r) => (r['items'] as List?) ?? []);
}
