import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'equipment_screen.dart' show equipmentCategoryLabels, equipmentStatuses;

const serviceTypes = ['routine_service', 'repair', 'inspection', 'warranty_claim'];

/// Equipment detail — mirrors the mockup: dark gradient hero (icon chip, name,
/// code · location, status pill), Log service / Mark under repair actions,
/// a detail-row card, and a service-history list with a type chip + spend.
/// Backed by equipment.ts GET/PATCH /:id, POST /:id/service, POST /:id/status.
class EquipmentDetailScreen extends StatefulWidget {
  final String id;
  const EquipmentDetailScreen({super.key, required this.id});
  @override
  State<EquipmentDetailScreen> createState() => _EquipmentDetailScreenState();
}

class _EquipmentDetailScreenState extends State<EquipmentDetailScreen> {
  Map<String, dynamic>? _equipment;
  List<dynamic> _logs = [];
  String? _error;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/equipment/${widget.id}');
      if (mounted) {
        setState(() {
          _equipment = (r['equipment'] as Map).cast<String, dynamic>();
          _logs = (r['serviceLogs'] as List?) ?? [];
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _markUnderRepair() async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mark under repair'),
        content: TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm')),
        ],
      ),
    );
    if (confirmed != true || reasonCtrl.text.trim().length < 3) return;
    try {
      await StaffApiClient.instance.post('/equipment/${widget.id}/status', {'status': 'under_maintenance', 'reason': reasonCtrl.text.trim()});
      _changed = true;
      _load();
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _changeStatus() async {
    String? status;
    final reasonCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Change status'),
          content: RadioGroup<String>(
            groupValue: status,
            onChanged: (v) => setDialogState(() => status = v),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...equipmentStatuses.where((s) => s != 'all').map((s) => RadioListTile<String>(title: Text(s), value: s)),
                const SizedBox(height: 8),
                TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (result != true || status == null || reasonCtrl.text.trim().length < 3) return;
    try {
      await StaffApiClient.instance.post('/equipment/${widget.id}/status', {'status': status, 'reason': reasonCtrl.text.trim()});
      _changed = true;
      _load();
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _logService({bool reportOnly = false}) async {
    final descCtrl = TextEditingController();
    final costCtrl = TextEditingController(text: '0');
    String type = reportOnly ? 'inspection' : 'routine_service';
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(reportOnly ? 'Report an issue' : 'Log service'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!reportOnly) ...[
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: serviceTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                  onChanged: (v) => setDialogState(() => type = v ?? type),
                ),
                const SizedBox(height: 12),
              ],
              TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'What was done / what broke')),
              if (!reportOnly) ...[
                const SizedBox(height: 12),
                TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cost (₹)')),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (result != true || descCtrl.text.trim().length < 2) return;
    try {
      await StaffApiClient.instance.post('/equipment/${widget.id}/service', {
        'type': type,
        'description': descCtrl.text.trim(),
        'cost': reportOnly ? 0 : ((double.tryParse(costCtrl.text) ?? 0) * 100).round(),
      });
      _changed = true;
      _load();
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = _equipment;
    final totalSpend = _logs.fold<num>(0, (s, l) => s + (((l as Map)['cost'] ?? 0) as num));
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(actions: [IconButton(icon: const Icon(Icons.build_outlined), tooltip: 'Change status', onPressed: _changeStatus)]),
        body: e == null
            ? Center(child: _error != null ? Text(_error!, style: TextStyle(color: c.danger)) : const CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  GradientHeroCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(RepwiseRadius.md)),
                          child: const Icon(Icons.fitness_center, color: RepwiseColors.lime, size: 26),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e['name']?.toString() ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                              Text('${e['assetTag'] ?? ''} · ${e['location'] ?? equipmentCategoryLabels[e['category']] ?? ''}', style: const TextStyle(color: Colors.white70)),
                              const SizedBox(height: 8),
                              if (e['nextServiceDue'] != null && (e['nextServiceDue'] as String).isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(color: RepwiseColors.lime, borderRadius: BorderRadius.circular(999)),
                                  child: Text('Service due ${formatDate(e['nextServiceDue'] as String?)}', style: const TextStyle(color: RepwiseColors.plum, fontWeight: FontWeight.w800, fontSize: 12)),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                      child: ElevatedButton.icon(onPressed: () => _logService(), icon: const Icon(Icons.build, size: 16), label: const Text('Log service')),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _markUnderRepair,
                        style: OutlinedButton.styleFrom(foregroundColor: c.danger, side: BorderSide(color: c.danger.withValues(alpha: 0.4))),
                        child: const Text('Mark under repair'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: () => _logService(reportOnly: true), child: const Text('Report an issue')),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                    child: Column(
                      children: [
                        _detailRow(c, 'Brand / model', '${e['brand'] ?? '—'} · ${e['model'] ?? '—'}'),
                        _detailRow(c, 'Serial number', e['serialNumber']?.toString().isNotEmpty == true ? e['serialNumber'].toString() : '—'),
                        _detailRow(c, 'Purchased', '${formatDate(e['purchaseDate'] as String?)} · ${inr(((e['purchaseCost'] ?? 0) as num) / 100)}'),
                        _detailRow(c, 'Warranty until', e['warrantyEndDate']?.toString().isNotEmpty == true ? formatDate(e['warrantyEndDate'] as String?) : '—'),
                        _detailRow(c, 'AMC until', e['amcEndDate']?.toString().isNotEmpty == true ? formatDate(e['amcEndDate'] as String?) : '—'),
                        _detailRow(c, 'Service every', (e['serviceDayOfMonth'] ?? 0) > 0 ? 'Day ${e['serviceDayOfMonth']} of month' : 'Not scheduled', last: true),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(children: [
                    const Expanded(child: Text('Service history', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                    Text('Spend ${inr(totalSpend / 100)}', style: TextStyle(color: c.muted, fontWeight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 8),
                  if (_logs.isEmpty) const EmptyRow('No service logged yet.'),
                  ..._logs.map((l) {
                    final m = (l as Map).cast<String, dynamic>();
                    final isRepair = m['type'] == 'repair' || m['type'] == 'warranty_claim';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                      child: ListTile(
                        leading: StatusBadge(label: isRepair ? 'Repair' : 'Service', tone: isRepair ? BadgeTone.due : BadgeTone.none),
                        title: Text(m['description']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${formatDate(m['date'] as String?)} · ${m['vendor'] ?? m['performedByName'] ?? ''}'),
                        trailing: Text((m['cost'] ?? 0) > 0 ? inr(((m['cost']) as num) / 100) : '₹0', style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    );
                  }),
                ],
              ),
      ),
    );
  }

  Widget _detailRow(RepwiseColorSet c, String label, String value, {bool last = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: c.line))),
        child: Row(children: [Expanded(child: Text(label, style: TextStyle(color: c.muted))), Text(value, style: const TextStyle(fontWeight: FontWeight.w700))]),
      );
}
