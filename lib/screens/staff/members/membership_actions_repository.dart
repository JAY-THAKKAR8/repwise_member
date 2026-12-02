import '../../../staff_api_client.dart';

/// Freeze / unfreeze / cancel a membership (memberships.ts, mounted at /memberships).
class MembershipActionsRepository {
  const MembershipActionsRepository();

  Future<void> unfreeze(String membershipId) => StaffApiClient.instance.post('/memberships/$membershipId/unfreeze');

  Future<void> freeze(String membershipId, {required String from, required String to, required String reason}) =>
      StaffApiClient.instance.post('/memberships/$membershipId/freeze', {'from': from, 'to': to, 'reason': reason});

  Future<void> cancel(String membershipId, {required String reason, Map<String, dynamic>? refund}) =>
      StaffApiClient.instance.post('/memberships/$membershipId/cancel', {'reason': reason, if (refund != null) 'refund': refund});
}
