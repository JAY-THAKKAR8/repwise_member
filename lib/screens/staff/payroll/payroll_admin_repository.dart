import '../../../staff_api_client.dart';

/// Admin payroll console — summary/generate/pay/email, settings, holidays,
/// advances, punch-request review, export. apps/api/src/routes/payroll.ts,
/// gated behind payroll.read/payroll.write (owners/managers), separate from
/// my_payroll_repository.dart's self-service punch clock (no perm gate there).
class PayrollAdminRepository {
  const PayrollAdminRepository();

  Future<Map<String, dynamic>> fetchSummary(String period) => StaffApiClient.instance.get<Map<String, dynamic>>('/payroll/summary', query: {'period': period});

  Future<Map<String, dynamic>> fetchSlip(String userId, String period) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/payroll/slips/$userId', query: {'period': period});
    return (r['item'] as Map).cast<String, dynamic>();
  }

  Future<void> generate(String userId, {required String period, num allowance = 0, String? advanceId, num advanceAmount = 0}) {
    return StaffApiClient.instance.post('/payroll/slips/$userId/generate', {'period': period, 'allowance': allowance, if (advanceId != null) 'advanceId': advanceId, 'advanceAmount': advanceAmount});
  }

  Future<int> generateAll(String period) async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/payroll/generate-all', {'period': period});
    return (r['created'] as num?)?.toInt() ?? 0;
  }

  Future<void> pay(String userId, {required String period, required num amount, String method = '', String reference = ''}) {
    return StaffApiClient.instance.post('/payroll/slips/$userId/pay', {'period': period, 'amount': amount, 'method': method, 'reference': reference});
  }

  Future<void> email(String userId, String period) => StaffApiClient.instance.post('/payroll/slips/$userId/email', {'period': period});

  Future<List<dynamic>> fetchPaidHistory() async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/payroll/paid-history');
    return (r['items'] as List?) ?? [];
  }

  Future<List<int>> exportXlsx(String period) => StaffApiClient.instance.getBytes('/payroll/export', query: {'period': period});

  // Settings
  Future<Map<String, dynamic>> fetchSettings() async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/payroll/settings');
    return (r['item'] as Map).cast<String, dynamic>();
  }

  Future<void> saveSettings(Map<String, dynamic> body) => StaffApiClient.instance.patch('/payroll/settings', body);

  // Holidays
  Future<List<dynamic>> fetchHolidays() async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/payroll/holidays');
    return (r['items'] as List?) ?? [];
  }

  Future<void> addHoliday(String date, String name) => StaffApiClient.instance.post('/payroll/holidays', {'date': date, 'name': name});

  Future<void> deleteHoliday(String id) => StaffApiClient.instance.delete('/payroll/holidays/$id');

  // Advances
  Future<List<dynamic>> fetchAdvances({String userId = ''}) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/payroll/advances', query: {if (userId.isNotEmpty) 'userId': userId});
    return (r['items'] as List?) ?? [];
  }

  Future<void> addAdvance({required String userId, required num amount, String reason = '', String? givenOn}) {
    return StaffApiClient.instance.post('/payroll/advances', {'userId': userId, 'amount': amount, 'reason': reason, if (givenOn != null) 'givenOn': givenOn});
  }

  // Punch requests
  Future<List<dynamic>> fetchPunchRequests({String status = 'pending'}) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/punch-requests', query: {'status': status});
    return (r['items'] as List?) ?? [];
  }

  Future<void> approveRequest(String id) => StaffApiClient.instance.post('/punch-requests/$id/approve');

  Future<void> rejectRequest(String id, {String reviewNote = ''}) => StaffApiClient.instance.post('/punch-requests/$id/reject', {'reviewNote': reviewNote});
}
