import '../../../staff_api_client.dart';

/// Self-service payroll — a staff member's own attendance punch clock and
/// payslip. apps/api/src/routes/payroll.ts's /staff-attendance/me and
/// /payroll/slips/me — deliberately NOT the admin payroll console (settings,
/// holidays, advances, generate/export for every staff member), which is a
/// separate, larger module tracked as its own backlog item.
class MyPayrollRepository {
  const MyPayrollRepository();

  Future<Map<String, dynamic>> fetchAttendance(String period) async {
    return StaffApiClient.instance.get<Map<String, dynamic>>('/staff-attendance/me', query: {'period': period});
  }

  Future<Map<String, dynamic>> punchIn() => StaffApiClient.instance.post<Map<String, dynamic>>('/staff-attendance/punch-in');

  Future<Map<String, dynamic>> punchOut() => StaffApiClient.instance.post<Map<String, dynamic>>('/staff-attendance/punch-out');

  Future<Map<String, dynamic>> fetchMySlip(String period) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/payroll/slips/me', query: {'period': period});
    return (r['item'] as Map).cast<String, dynamic>();
  }
}
