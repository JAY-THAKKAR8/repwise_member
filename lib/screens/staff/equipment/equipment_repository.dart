import '../../../staff_api_client.dart';

/// Thin wrapper around StaffApiClient for the Equipment module — the only
/// place equipment.ts endpoints are called from. Returns plain maps/lists
/// (no model classes yet, matching the rest of the app); throws ApiError,
/// same as every other StaffApiClient caller.
class EquipmentRepository {
  const EquipmentRepository();

  Future<({List<dynamic> items, int total})> fetchList({
    required String category,
    required String status,
    required String search,
    required int page,
    required int limit,
  }) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>(
      '/equipment',
      query: {'category': category, 'status': status, 'q': search, 'page': page, 'limit': limit},
    );
    return (items: (r['items'] as List?) ?? [], total: (r['total'] as num?)?.toInt() ?? 0);
  }

  Future<Map<String, dynamic>> fetchSummary() => StaffApiClient.instance.get<Map<String, dynamic>>('/equipment/summary');
}
