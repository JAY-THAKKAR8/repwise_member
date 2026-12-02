import '../../../staff_api_client.dart';

/// Branches — admin.ts /branches.
class BranchesRepository {
  const BranchesRepository();

  Future<List<dynamic>> fetchList() async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/branches');
    return (r['items'] as List?) ?? [];
  }
}
