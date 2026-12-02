import '../../../staff_api_client.dart';

/// Gym's own Repwise subscription — subscription.ts.
class BillingRepository {
  const BillingRepository();

  Future<Map<String, dynamic>?> fetchSubscription() async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/subscription');
    return (r['subscription'] as Map?)?.cast<String, dynamic>();
  }

  Future<List<dynamic>> fetchPayments() async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/subscription/payments');
    return (r['items'] as List?) ?? [];
  }

  Future<String?> pay(int months) async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/subscription/pay', {'months': months});
    return r['url']?.toString();
  }

  Future<void> cancelPayment(String id) => StaffApiClient.instance.post('/subscription/payments/$id/cancel');
}
