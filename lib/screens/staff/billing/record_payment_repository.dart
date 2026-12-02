import '../../../staff_api_client.dart';

/// Picks one of the member's open invoices and records a payment against it
/// (POST /billing/invoices/:id/payments).
class RecordPaymentRepository {
  const RecordPaymentRepository();

  Future<List<dynamic>> fetchOpenInvoices(String memberName) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/billing/invoices', query: {'q': memberName, 'status': 'open'});
    return (r['items'] as List?) ?? [];
  }

  Future<void> recordPayment(String invoiceId, {required int amountPaise, required String method}) =>
      StaffApiClient.instance.post('/billing/invoices/$invoiceId/payments', {'amount': amountPaise, 'method': method});
}
