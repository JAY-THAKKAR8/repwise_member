import '../../../staff_api_client.dart';

/// Desk check-in — door log + search-by-code check-in/checkout.
/// apps/api/src/routes/checkin.ts.
class CheckinRepository {
  const CheckinRepository();

  Future<Map<String, dynamic>> fetchToday({String? from, String? to}) {
    return StaffApiClient.instance.get<Map<String, dynamic>>('/checkin/today', query: {if (from != null) 'from': from, if (to != null) 'to': to});
  }

  Future<Map<String, dynamic>?> searchFirstMember(String q) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/members/search', query: {'q': q.trim()});
    final items = (r['items'] as List?) ?? [];
    return items.isNotEmpty ? (items.first as Map).cast<String, dynamic>() : null;
  }

  Future<Map<String, dynamic>> checkIn(String memberId) => StaffApiClient.instance.post<Map<String, dynamic>>('/checkin', {'memberId': memberId, 'method': 'desk'});

  Future<void> checkOut(String confirmToken) => StaffApiClient.instance.post('/checkin/checkout', {'confirmToken': confirmToken});
}
