import '../../../staff_api_client.dart';

const dietGoals = ['weight_loss', 'weight_gain', 'muscle_gain', 'maintenance', 'general'];
const dietGoalLabels = {'weight_loss': 'Weight loss', 'weight_gain': 'Weight gain', 'muscle_gain': 'Muscle gain', 'maintenance': 'Maintenance', 'general': 'General'};

/// Macro/calorie-tracked diet plans — web calls this "Macro plans"; the
/// backend file is (confusingly) dietPlans.ts, mounted at /diet-plans. Not
/// the same thing as carePlans.ts's free-text "Diet plans"/"Workout plans".
class MacroPlansRepository {
  const MacroPlansRepository();

  Future<List<dynamic>> fetchList({required String scope, String memberId = '', String q = ''}) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/diet-plans', query: {'scope': scope, 'memberId': memberId, 'q': q});
    return (r['items'] as List?) ?? [];
  }

  Future<Map<String, dynamic>> fetchOne(String id) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/diet-plans/$id');
    return (r['plan'] as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/diet-plans', body);
    return (r['plan'] as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> update(String id, Map<String, dynamic> body) async {
    final r = await StaffApiClient.instance.patch<Map<String, dynamic>>('/diet-plans/$id', body);
    return (r['plan'] as Map).cast<String, dynamic>();
  }

  Future<void> delete(String id) => StaffApiClient.instance.delete('/diet-plans/$id');

  /// Copies a template into a brand-new plan assigned to this member — unlike
  /// carePlans.ts's assign (which replaces a shared member list in place),
  /// this creates a separate, independently-editable plan.
  Future<Map<String, dynamic>> assign(String templateId, String memberId) async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/diet-plans/$templateId/assign', {'memberId': memberId});
    return (r['plan'] as Map).cast<String, dynamic>();
  }

  Future<List<dynamic>> searchMembers(String q) async {
    final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/members/search', query: {'q': q.trim()});
    return (r['items'] as List?) ?? [];
  }
}
