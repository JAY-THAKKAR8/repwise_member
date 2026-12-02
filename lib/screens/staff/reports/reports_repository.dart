import '../../../staff_api_client.dart';

// Matches web's reports page exactly (30 days / 90 days / 12 months); the
// backend clamps `days` to [7, 365] regardless, default 30.
const reportsRangeOptions = {'30 days': 30, '90 days': 90, '12 months': 365};

/// Analytics dashboard — apps/api/src/routes/insights.ts GET /insights/reports.
class ReportsRepository {
  const ReportsRepository();

  /// allBranches mirrors web's independent "This branch / All branches" scope
  /// toggle on this page — separate from the app-wide branch picker, which
  /// this call deliberately bypasses (see StaffApiClient.get's allBranches param).
  Future<Map<String, dynamic>> fetchReports(int days, {bool allBranches = false}) =>
      StaffApiClient.instance.get<Map<String, dynamic>>('/insights/reports', query: {'days': days}, allBranches: allBranches);
}
