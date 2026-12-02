import '../../../staff_api_client.dart';

/// Edit profile fields + WhatsApp opt-in (PATCH /members/:id).
class EditMemberRepository {
  const EditMemberRepository();

  Future<void> update(String memberId, Map<String, dynamic> body) => StaffApiClient.instance.patch('/members/$memberId', body);
}
