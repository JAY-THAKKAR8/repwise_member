import '../../../staff_api_client.dart';

const inventoryTxnPageSize = 25;

/// Gym shop — supplements/merchandise. apps/api/src/routes/inventory.ts in
/// full: products catalog, suppliers, and a stock-movement ledger (purchase
/// via /stock-in, sale via /sell — the model also defines an 'adjustment'
/// kind, but no route creates one, so there's no UI action for it either).
class InventoryRepository {
  const InventoryRepository();

  Future<({List<dynamic> items, List<dynamic> categories})> fetchProducts({String category = '', String search = '', bool lowStock = false}) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/inventory/products', query: {
      if (category.isNotEmpty) 'category': category,
      'q': search,
      if (lowStock) 'lowStock': '1',
    });
    return (items: (r['items'] as List?) ?? [], categories: (r['categories'] as List?) ?? []);
  }

  Future<void> createProduct(Map<String, dynamic> body) => StaffApiClient.instance.post('/inventory/products', body);
  Future<void> updateProduct(String id, Map<String, dynamic> body) => StaffApiClient.instance.patch('/inventory/products/$id', body);

  Future<List<dynamic>> fetchSuppliers() async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/inventory/suppliers');
    return (r['items'] as List?) ?? [];
  }

  Future<void> createSupplier(Map<String, dynamic> body) => StaffApiClient.instance.post('/inventory/suppliers', body);
  Future<void> deleteSupplier(String id) => StaffApiClient.instance.delete('/inventory/suppliers/$id');

  Future<({List<dynamic> items, int total, int page, int limit})> fetchTxns({required String kind, required int page}) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/inventory/txns', query: {
      'page': page,
      'limit': inventoryTxnPageSize,
      if (kind.isNotEmpty) 'kind': kind,
    });
    return (
      items: (r['items'] as List?) ?? [],
      total: (r['total'] as num?)?.toInt() ?? 0,
      page: (r['page'] as num?)?.toInt() ?? page,
      limit: (r['limit'] as num?)?.toInt() ?? inventoryTxnPageSize,
    );
  }

  Future<void> stockIn({required String productId, required int qty, required int unitCostPaise, String? supplierId}) => StaffApiClient.instance.post('/inventory/stock-in', {
        'productId': productId,
        'qty': qty,
        'unitCost': unitCostPaise,
        if (supplierId != null && supplierId.isNotEmpty) 'supplierId': supplierId,
      });

  Future<void> sell({required String productId, required int qty, required int unitPricePaise, String? memberId, required String method}) => StaffApiClient.instance.post('/inventory/sell', {
        'productId': productId,
        'qty': qty,
        'unitPrice': unitPricePaise,
        if (memberId != null) 'memberId': memberId,
        'method': method,
      });

  Future<List<dynamic>> searchMembers(String q) async {
    if (q.trim().length < 2) return [];
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/members/search', query: {'q': q.trim()});
    return (r['items'] as List?) ?? [];
  }
}
