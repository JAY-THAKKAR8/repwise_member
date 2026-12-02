import '../../../staff_api_client.dart';

/// POST /leads.
class AddLeadRepository {
  const AddLeadRepository();

  Future<void> create(Map<String, dynamic> body) => StaffApiClient.instance.post('/leads', body);
}
