import '../../../staff_api_client.dart';

/// WhatsApp messaging credits wallet — balance, ledger, delivered-messages
/// log, recharge packages/order. apps/api/src/routes/wallet.ts.
class WalletRepository {
  const WalletRepository();

  Future<Map<String, dynamic>> fetchBalance() => StaffApiClient.instance.get<Map<String, dynamic>>('/wallet');

  Future<({List<dynamic> items, int total})> fetchTransactions({required int page, int limit = 20}) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/wallet/transactions', query: {'page': page, 'limit': limit});
    return (items: (r['items'] as List?) ?? [], total: (r['total'] as num?)?.toInt() ?? 0);
  }

  Future<({List<dynamic> items, int total})> fetchMessages({required int page, int limit = 20}) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/wallet/messages', query: {'page': page, 'limit': limit});
    return (items: (r['items'] as List?) ?? [], total: (r['total'] as num?)?.toInt() ?? 0);
  }

  Future<List<dynamic>> fetchPackages() async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/wallet/packages');
    return (r['items'] as List?) ?? [];
  }

  Future<String?> recharge(String packageId) async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/wallet/recharge', {'packageId': packageId});
    return r['url']?.toString();
  }
}
