import '../../../staff_api_client.dart';

/// Add/edit a membership or PT plan (POST/PATCH /plans).
class PlanFormRepository {
  const PlanFormRepository();

  Future<void> create(Map<String, dynamic> body) => StaffApiClient.instance.post('/plans', body);
  Future<void> update(String planId, Map<String, dynamic> body) => StaffApiClient.instance.patch('/plans/$planId', body);
}
