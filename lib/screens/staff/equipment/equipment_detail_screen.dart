import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'equipment_detail_cubit.dart';
import 'equipment_detail_repository.dart';
import 'equipment_screen.dart' show equipmentCategoryLabels, equipmentStatuses;

const serviceTypes = ['routine_service', 'repair', 'inspection', 'warranty_claim'];

/// Equipment detail — mirrors the mockup: dark gradient hero (icon chip, name,
/// code · location, status pill), Log service / Mark under repair actions,
/// a detail-row card, and a service-history list with a type chip + spend.
/// Backed by equipment.ts GET/PATCH /:id, POST /:id/service, POST /:id/status.
class EquipmentDetailScreen extends StatelessWidget {
  final String id;
  const EquipmentDetailScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => EquipmentDetailCubit(const EquipmentDetailRepository(), id)..load(),
      child: const _EquipmentDetailView(),
    );
  }
}

class _EquipmentDetailView extends StatelessWidget {
  const _EquipmentDetailView();

  Future<void> _markUnderRepair(BuildContext context) async {
    final cubit = context.read<EquipmentDetailCubit>();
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
    await cubit.setStatus('under_maintenance', reasonCtrl.text.trim());
  }

  Future<void> _changeStatus(BuildContext context) async {
    final cubit = context.read<EquipmentDetailCubit>();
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
    await cubit.setStatus(status!, reasonCtrl.text.trim());
  }

  Future<void> _logService(BuildContext context, {bool reportOnly = false}) async {
    final cubit = context.read<EquipmentDetailCubit>();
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
    await cubit.logService(type: type, description: descCtrl.text.trim(), cost: reportOnly ? 0 : ((double.tryParse(costCtrl.text) ?? 0) * 100).round());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<EquipmentDetailCubit, EquipmentDetailState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<EquipmentDetailCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final e = state.equipment;
        final totalSpend = state.logs.fold<num>(0, (s, l) => s + (((l as Map)['cost'] ?? 0) as num));
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) Navigator.of(context).pop(state.changed);
          },
          child: Scaffold(
            appBar: AppBar(actions: [IconButton(icon: const Icon(Icons.build_outlined), tooltip: 'Change status', onPressed: () => _changeStatus(context))]),
            body: e == null
                ? Center(child: state.error != null ? Text(state.error!, style: TextStyle(color: c.danger)) : const CircularProgressIndicator())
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
                      child: ElevatedButton.icon(onPressed: () => _logService(context), icon: const Icon(Icons.build, size: 16), label: const Text('Log service')),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _markUnderRepair(context),
                        style: OutlinedButton.styleFrom(foregroundColor: c.danger, side: BorderSide(color: c.danger.withValues(alpha: 0.4))),
                        child: const Text('Mark under repair'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: () => _logService(context, reportOnly: true), child: const Text('Report an issue')),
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
                  if (state.logs.isEmpty) const EmptyRow('No service logged yet.'),
                  ...state.logs.map((l) {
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
      },
    );
  }

  Widget _detailRow(RepwiseColorSet c, String label, String value, {bool last = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: c.line))),
        child: Row(children: [Expanded(child: Text(label, style: TextStyle(color: c.muted))), Text(value, style: const TextStyle(fontWeight: FontWeight.w700))]),
      );
}
