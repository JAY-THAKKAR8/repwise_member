import '../../../staff_api_client.dart';

/// A single credit note — apps/api/src/routes/billing.ts GET /billing/credit-notes/:id.
class CreditNoteDetailRepository {
  const CreditNoteDetailRepository();

  Future<Map<String, dynamic>> fetchOne(String creditNoteId) => StaffApiClient.instance.get<Map<String, dynamic>>('/billing/credit-notes/$creditNoteId');
}
