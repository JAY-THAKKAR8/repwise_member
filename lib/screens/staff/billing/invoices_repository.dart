import '../../../staff_api_client.dart';

const invoicesPageSize = 20;

/// Invoice ledger — apps/api/src/routes/billing.ts GET /billing/invoices.
class InvoicesRepository {
  const InvoicesRepository();

  Future<Map<String, dynamic>> fetchList({required String status, required String q, String? from, String? to, required int page}) {
    return StaffApiClient.instance.get<Map<String, dynamic>>(
      '/billing/invoices',
      query: {'status': status == 'all' ? '' : status, 'q': q, if (from != null) 'from': from, if (to != null) 'to': to, 'page': page, 'limit': invoicesPageSize},
    );
  }
}
