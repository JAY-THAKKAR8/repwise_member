import '../../../staff_api_client.dart';

/// POST /expenses.
class AddExpenseRepository {
  const AddExpenseRepository();

  Future<void> create(Map<String, dynamic> body) => StaffApiClient.instance.post('/expenses', body);
}
