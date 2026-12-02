import '../../../staff_api_client.dart';

/// Gym profile/GST fields — admin.ts PATCH /settings, shared with DeskRulesTab,
/// BillingTab, WhatsappTab, and anywhere else that just needs to read the
/// gym's name/UPI ID/GST status (e.g. building a WhatsApp pay link) without
/// showing the settings form itself.
class GymSettingsRepository {
  const GymSettingsRepository();

  // Process-wide cache: name/UPI/GST rarely change mid-session and several
  // unrelated screens (invoices, dues, care plans) each want a quick read of
  // them just to build a WhatsApp message — not worth a /settings round trip
  // per screen open. save() below invalidates it.
  static Map<String, dynamic>? _cached;

  Future<Map<String, dynamic>> fetchGym({bool forceRefresh = false}) async {
    if (!forceRefresh && _cached != null) return _cached!;
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/settings');
    final gym = (r['gym'] as Map).cast<String, dynamic>();
    _cached = gym;
    return gym;
  }

  Future<void> save(Map<String, dynamic> body) async {
    await StaffApiClient.instance.patch('/settings', body);
    _cached = null;
  }
}
