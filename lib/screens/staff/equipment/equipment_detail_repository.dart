import '../../../staff_api_client.dart';

/// A single equipment item — apps/api/src/routes/equipment.ts.
class EquipmentDetailRepository {
  const EquipmentDetailRepository();

  Future<Map<String, dynamic>> fetchOne(String id) => StaffApiClient.instance.get<Map<String, dynamic>>('/equipment/$id');

  Future<void> setStatus(String id, String status, String reason) => StaffApiClient.instance.post('/equipment/$id/status', {'status': status, 'reason': reason});

  Future<void> logService(String id, {required String type, required String description, required int cost}) {
    return StaffApiClient.instance.post('/equipment/$id/service', {'type': type, 'description': description, 'cost': cost});
  }
}
