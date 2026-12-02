import '../../../staff_api_client.dart';

/// Ad-hoc invoice (supplements, PT add-on, locker, etc) — POST /billing/invoices.
class NewInvoiceRepository {
  const NewInvoiceRepository();

  Future<List<dynamic>> searchMembers(String q) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/members/search', query: {'q': q.trim()});
    return (r['items'] as List?) ?? [];
  }

  Future<void> createInvoice(Map<String, dynamic> body) => StaffApiClient.instance.post('/billing/invoices', body);
}
