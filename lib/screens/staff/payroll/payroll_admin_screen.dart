import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'advances_sheet.dart';
import 'holidays_sheet.dart';
import 'payroll_admin_cubit.dart';
import 'payroll_admin_repository.dart';
import 'payroll_settings_sheet.dart';
import 'punch_requests_sheet.dart';
import 'slip_preview_sheet.dart';

const _monthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

String _periodLabel(String period) {
  final parts = period.split('-');
  final m = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 1;
  return '${_monthNames[(m - 1).clamp(0, 11)]} ${parts.first}';
}

/// Admin payroll console — mirrors web's /payroll page: period picker, 3 KPI
/// tiles, generate-all/export actions, pending-punch-requests banner, a
/// searchable staff list (tap to preview/pay/email a slip), paid history.
/// Gated behind payroll.read/payroll.write — see more_screen.dart.
class PayrollAdminScreen extends StatelessWidget {
  const PayrollAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PayrollAdminCubit(const PayrollAdminRepository())..load(),
      child: const _PayrollAdminView(),
    );
  }
}

class _PayrollAdminView extends StatefulWidget {
  const _PayrollAdminView();
  @override
  State<_PayrollAdminView> createState() => _PayrollAdminViewState();
}

class _PayrollAdminViewState extends State<_PayrollAdminView> {
  int _tab = 0;

  Future<void> _pickPeriod(BuildContext context) async {
    final cubit = context.read<PayrollAdminCubit>();
    final now = DateTime.now();
    final options = List.generate(24, (i) => DateTime(now.year, now.month - i));
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: 400,
          child: ListView(
            children: options.map((m) {
              final p = '${m.year.toString().padLeft(4, '0')}-${m.month.toString().padLeft(2, '0')}';
              return ListTile(title: Text(_periodLabel(p)), onTap: () => Navigator.pop(ctx, p));
            }).toList(),
          ),
        ),
      ),
    );
    if (picked != null) cubit.setPeriod(picked);
  }

  Future<void> _export(BuildContext context) async {
    final cubit = context.read<PayrollAdminCubit>();
    final bytes = await cubit.exportXlsx();
    if (bytes == null || !context.mounted) return;
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/payroll-${cubit.state.period}.xlsx');
    await file.writeAsBytes(bytes);
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved to ${file.path}')));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<PayrollAdminCubit, PayrollAdminState>(
      listenWhen: (prev, next) => (prev.snackbarError != next.snackbarError && next.snackbarError != null) || (prev.toast != next.toast && next.toast != null),
      listener: (context, state) {
        final cubit = context.read<PayrollAdminCubit>();
        if (state.snackbarError != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
          cubit.clearSnackbarError();
        }
        if (state.toast != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.toast!)));
          cubit.clearToast();
        }
      },
      builder: (context, state) {
        final cubit = context.read<PayrollAdminCubit>();
        if (state.loading && state.firstLoad) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        if (state.error != null && state.firstLoad) return Scaffold(body: Center(child: Text(state.error!, style: TextStyle(color: c.danger))));
        return Scaffold(
          appBar: AppBar(
            title: const Text('Staff payroll'),
            actions: [
              TextButton(onPressed: () => _pickPeriod(context), child: Text(_periodLabel(state.period), style: const TextStyle(color: Colors.white))),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'advances') {
                    await showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => AdvancesSheet(staff: state.staff));
                  } else if (v == 'holidays') {
                    await showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => const HolidaysSheet());
                  } else if (v == 'settings') {
                    await showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => const PayrollSettingsSheet());
                  }
                },
                itemBuilder: (ctx) => const [
                  PopupMenuItem(value: 'advances', child: Text('Advances')),
                  PopupMenuItem(value: 'holidays', child: Text('Holidays')),
                  PopupMenuItem(value: 'settings', child: Text('Settings')),
                ],
              ),
            ],
          ),
          body: Column(
            children: [
              if (state.loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: cubit.load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Row(children: [
                        Expanded(child: MetricTile(label: 'Est. payable', value: inr(((state.totals['estPayable'] ?? 0) as num) / 100))),
                        const SizedBox(width: 10),
                        Expanded(child: MetricTile(label: 'Paid', value: inr(((state.totals['paid'] ?? 0) as num) / 100), tint: c.ok)),
                        const SizedBox(width: 10),
                        Expanded(child: MetricTile(label: 'Remaining', value: inr(((state.totals['remaining'] ?? 0) as num) / 100), danger: true)),
                      ]),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        ElevatedButton.icon(
                          onPressed: state.generatingAll ? null : cubit.generateAll,
                          icon: state.generatingAll ? const SizedBox(height: 14, width: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.bolt, size: 18),
                          label: const Text('Generate all'),
                        ),
                        OutlinedButton.icon(
                          onPressed: state.exporting ? null : () => _export(context),
                          icon: state.exporting ? const SizedBox(height: 14, width: 14, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.file_download_outlined, size: 18),
                          label: const Text('Export'),
                        ),
                      ]),
                      const SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                        child: ListTile(
                          leading: const Icon(Icons.assignment_outlined),
                          title: const Text('Staff requests', style: TextStyle(fontWeight: FontWeight.w700)),
                          trailing: StatusBadge(label: '${state.pendingRequests} punch requests', tone: state.pendingRequests > 0 ? BadgeTone.expiring : BadgeTone.active),
                          onTap: () async {
                            await showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => const PunchRequestsSheet());
                            cubit.load();
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      SegmentedButton<int>(
                        segments: const [ButtonSegment(value: 0, label: Text('Salary slips')), ButtonSegment(value: 1, label: Text('Paid history'))],
                        selected: {_tab},
                        onSelectionChanged: (s) => setState(() => _tab = s.first),
                      ),
                      const SizedBox(height: 12),
                      if (_tab == 0) ..._slipsList(context, c, state, cubit) else _PaidHistoryList(repo: const PayrollAdminRepository()),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _slipsList(BuildContext context, RepwiseColorSet c, PayrollAdminState state, PayrollAdminCubit cubit) {
    final filtered = state.filteredStaff;
    return [
      TextField(decoration: const InputDecoration(hintText: 'Search staff name or ID', prefixIcon: Icon(Icons.search), isDense: true), onChanged: cubit.setSearch),
      const SizedBox(height: 10),
      if (filtered.isEmpty)
        const EmptyRow('No staff found.')
      else
        ...filtered.map((s) {
          final m = (s as Map).cast<String, dynamic>();
          final status = m['status']?.toString() ?? 'not_generated';
          final parts = <String>[];
          if ((m['absentDays'] ?? 0) > 0) parts.add('${m['absentDays']} Absent');
          if ((m['halfDays'] ?? 0) > 0) parts.add('${m['halfDays']} Half-day');
          if ((m['leaveDays'] ?? 0) > 0) parts.add('${m['leaveDays']} Leave');
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
            child: ListTile(
              leading: CircleAvatar(backgroundColor: c.accentSoft, child: Text((m['name']?.toString() ?? '').substring(0, (m['name']?.toString().length ?? 0).clamp(0, 2)).toUpperCase())),
              title: Text(m['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${m['presentDays'] ?? 0}/${m['workingDays'] ?? 0} days · ${parts.isEmpty ? 'All clear' : parts.join(' · ')}'),
                  if (((m['commission'] ?? 0) as num) > 0)
                    Text(
                      '+${inr(((m['commission'] ?? 0) as num) / 100)} commission (${m['commissionSessions'] ?? 0} session${(m['commissionSessions'] ?? 0) == 1 ? '' : 's'})',
                      style: TextStyle(color: c.ok, fontSize: 12),
                    ),
                ],
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(inr(((m['netPayable'] ?? 0) as num) / 100), style: const TextStyle(fontWeight: FontWeight.w800)),
                  StatusBadge(label: status.replaceAll('_', ' '), tone: status == 'paid' ? BadgeTone.active : status == 'generated' ? BadgeTone.expiring : BadgeTone.none),
                ],
              ),
              onTap: () async {
                await showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => SlipPreviewSheet(userId: m['userId'].toString(), userName: m['name']?.toString() ?? '', period: state.period),
                );
                cubit.load();
              },
            ),
          );
        }),
    ];
  }
}

class _PaidHistoryList extends StatefulWidget {
  final PayrollAdminRepository repo;
  const _PaidHistoryList({required this.repo});
  @override
  State<_PaidHistoryList> createState() => _PaidHistoryListState();
}

class _PaidHistoryListState extends State<_PaidHistoryList> {
  List<dynamic> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    widget.repo.fetchPaidHistory().then((v) {
      if (mounted) setState(() {
        _items = v;
        _loading = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    if (_items.isEmpty) return const EmptyRow('No paid slips yet.');
    return Column(
      children: _items.map((e) {
        final m = (e as Map).cast<String, dynamic>();
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
          child: ListTile(
            title: Text(m['userName']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${_periodLabel(m['period']?.toString() ?? '')} · ${formatDate(m['paidAt'] as String?)}${(m['paidMethod'] ?? '').toString().isNotEmpty ? ' · ${m['paidMethod']}' : ''}'),
            trailing: Text(inr(((m['paidAmount'] ?? 0) as num) / 100), style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        );
      }).toList(),
    );
  }
}
