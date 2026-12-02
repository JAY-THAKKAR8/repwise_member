import '../../../staff_api_client.dart';

/// A single member's profile, memberships and invoices. apps/api/src/routes/members.ts.
class MemberDetailRepository {
  const MemberDetailRepository();

  Future<Map<String, dynamic>> fetchOne(String memberId) => StaffApiClient.instance.get<Map<String, dynamic>>('/members/$memberId');

  Future<String> resetPin(String memberId) async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/members/$memberId/pin');
    return r['pin']?.toString() ?? '';
  }

  Future<void> archive(String memberId, String reason) {
    return StaffApiClient.instance.post('/members/$memberId/archive', {'archived': true, 'reason': reason});
  }

  /// `photo` is a data: URL — the backend resolves it to a stored file and
  /// returns a /api/files/:id path (same shape used for attachments, the
  /// gym logo, etc.).
  Future<void> updatePhoto(String memberId, String photoDataUrl) => StaffApiClient.instance.patch('/members/$memberId', {'photo': photoDataUrl});

  Future<void> addAttachment(String memberId, String name, String photoDataUrl) =>
      StaffApiClient.instance.post('/members/$memberId/attachments', {'name': name, 'photo': photoDataUrl});

  Future<void> removeAttachment(String memberId, String attachmentId) => StaffApiClient.instance.delete('/members/$memberId/attachments/$attachmentId');

  Future<void> addMeasurement(String memberId, {required String date, double? weightKg, double? bodyFatPct, double? muscleMassPct}) {
    return StaffApiClient.instance.post('/members/$memberId/measurements', {
      'date': date,
      if (weightKg != null) 'weightKg': weightKg,
      if (bodyFatPct != null) 'bodyFatPct': bodyFatPct,
      if (muscleMassPct != null) 'muscleMassPct': muscleMassPct,
    });
  }

  Future<void> removeMeasurement(String memberId, String measurementId) => StaffApiClient.instance.delete('/members/$memberId/measurements/$measurementId');

  Future<void> updateConsent(String memberId, {bool? healthDeclaration, bool? liabilityWaiver}) {
    return StaffApiClient.instance.patch('/members/$memberId/consent-forms', {
      if (healthDeclaration != null) 'healthDeclaration': healthDeclaration,
      if (liabilityWaiver != null) 'liabilityWaiver': liabilityWaiver,
    });
  }
}
