import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';

const expensesPageSize = 20;

/// Expenses — apps/api/src/routes/expenses.ts.
class ExpensesRepository {
  const ExpensesRepository();

  Future<Map<String, dynamic>> fetchList({required String from, required String to, required int page}) {
    return StaffApiClient.instance.get<Map<String, dynamic>>('/expenses', query: {'from': from, 'to': to, 'page': page, 'limit': expensesPageSize});
  }

  /// Best-effort — returns null on any failure (including a plain gym with no
  /// finance permission), the caller treats that the same as "not available".
  Future<int?> fetchCollectedThisMonth() async {
    try {
      final d = await StaffApiClient.instance.get<Map<String, dynamic>>('/insights/dashboard');
      if (d['finance'] != true) return null;
      return (((d['collected'] as Map?)?['month'] ?? 0) as num).toInt();
    } on ApiError catch (_) {
      return null;
    }
  }

  Future<void> voidExpense(String id, String reason) => StaffApiClient.instance.post('/expenses/$id/void', {'reason': reason});
}
