import '../../../staff_api_client.dart';

/// A single invoice — apps/api/src/routes/billing.ts.
class InvoiceDetailRepository {
  const InvoiceDetailRepository();

  Future<Map<String, dynamic>> fetchOne(String invoiceId) => StaffApiClient.instance.get<Map<String, dynamic>>('/billing/invoices/$invoiceId');

  Future<void> voidInvoice(String invoiceId, String reason) => StaffApiClient.instance.post('/billing/invoices/$invoiceId/void', {'reason': reason});

  Future<void> creditNote(String invoiceId, Map<String, dynamic> body) => StaffApiClient.instance.post('/billing/invoices/$invoiceId/credit-note', body);
}
