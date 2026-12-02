import '../../../staff_api_client.dart';

const duesPageSize = 20;

/// Members with an outstanding balance — apps/api/src/routes/billing.ts GET /billing/dues.
class DuesRepository {
  const DuesRepository();

  Future<Map<String, dynamic>> fetchList({required int page}) {
    return StaffApiClient.instance.get<Map<String, dynamic>>('/billing/dues', query: {'page': page, 'limit': duesPageSize});
  }

  /// Signs a one-amount pay-link token server-side (apps/api/src/routes/members.ts
  /// POST /:id/pay-link) — the token itself is the credential, so the member
  /// opens it with no portal sign-in and can't edit the amount in the URL.
  Future<String> createPayLink(String memberId, int amountPaise, String note) async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/members/$memberId/pay-link', {'amount': amountPaise, 'note': note});
    return r['token'] as String;
  }
}
