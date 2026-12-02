import '../../staff_api_client.dart';

const membersPageSize = 20;

/// Members list — apps/api/src/routes/members.ts.
class MembersRepository {
  const MembersRepository();

  Future<Map<String, dynamic>> fetchList({
    required String q,
    required String status,
    required String sort,
    String? from,
    String? to,
    required int page,
  }) {
    return StaffApiClient.instance.get<Map<String, dynamic>>(
      '/members',
      query: {'q': q, 'status': status, 'sort': sort, if (from != null) 'from': from, if (to != null) 'to': to, 'page': page, 'limit': membersPageSize},
    );
  }

  Future<void> archiveBulk(List<String> ids, bool archived, String reason) {
    return StaffApiClient.instance.post('/members/archive-bulk', {'ids': ids, 'archived': archived, 'reason': reason});
  }

  Future<int> deleteBulk(List<String> ids, String reason) async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/members/delete-bulk', {'ids': ids, 'reason': reason});
    return (r['deleted'] as num?)?.toInt() ?? 0;
  }
}
