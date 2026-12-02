import '../../../staff_api_client.dart';

/// Staff accounts — admin.ts /staff.
class StaffRepository {
  const StaffRepository();

  Future<List<dynamic>> fetchList() async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/staff');
    return (r['items'] as List?) ?? [];
  }

  /// The real, live permission table — every PERMS key grouped by feature.
  /// Read-only: roles aren't editable per-gym, this is for transparency.
  Future<Map<String, dynamic>> fetchPermsMatrix() => StaffApiClient.instance.get<Map<String, dynamic>>('/perms-matrix');
}
