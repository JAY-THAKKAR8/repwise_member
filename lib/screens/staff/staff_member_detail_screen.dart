import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'members/edit_member_sheet.dart';
import 'members/member_detail_cubit.dart';
import 'members/member_detail_repository.dart';
import 'members/member_documents_screen.dart';
import 'members/membership_actions.dart';
import 'members/renew_plan_screen.dart';
import 'members/send_alert_sheet.dart';

/// Member detail — mirrors the mockup: header with status/plan badges, a
/// Call/WhatsApp/Renew/Freeze quick-action row, a dark current-plan hero with
/// a lime progress bar, mini-stats, and recent invoices. Backed by GET /members/:id.
/// Bloc/Cubit-converted.
class StaffMemberDetailScreen extends StatelessWidget {
  final String memberId;
  const StaffMemberDetailScreen({super.key, required this.memberId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MemberDetailCubit(const MemberDetailRepository(), memberId)..load(),
      child: _MemberDetailView(memberId: memberId),
    );
  }
}

class _MemberDetailView extends StatelessWidget {
  final String memberId;
  const _MemberDetailView({required this.memberId});

  Future<void> _resetPin(BuildContext context) async {
    final cubit = context.read<MemberDetailCubit>();
    await cubit.resetPin();
    if (!context.mounted) return;
    final pin = cubit.state.newPin;
    if (pin == null || pin.isEmpty) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New PIN'),
        content: Text('PIN: $pin\n\nShare this with the member.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );
    cubit.clearNewPin();
  }

  Future<void> _archive(BuildContext context) async {
    final cubit = context.read<MemberDetailCubit>();
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Archive member'),
        content: TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Archive')),
        ],
      ),
    );
    if (confirmed != true || reasonCtrl.text.trim().length < 3) return;
    final ok = await cubit.archive(reasonCtrl.text.trim());
    if (ok && context.mounted) Navigator.of(context).pop(true);
  }

  Future<void> _freezeOrRenewCurrent(BuildContext context, Map? currentMembership) async {
    final cubit = context.read<MemberDetailCubit>();
    if (currentMembership == null) {
      final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => RenewPlanScreen(memberId: memberId)));
      if (changed == true) {
        cubit.markChanged();
        cubit.load();
      }
      return;
    }
    final changed = await showMembershipActionDialog(context, membershipId: currentMembership['_id'].toString(), status: currentMembership['status'].toString());
    if (changed) {
      cubit.markChanged();
      cubit.load();
    }
  }

  double _planProgress(Map<String, dynamic> current) {
    final start = DateTime.tryParse(current['start']?.toString() ?? '');
    final end = DateTime.tryParse(current['end']?.toString() ?? '');
    if (start == null || end == null) return 1;
    final total = end.difference(start).inDays;
    final left = (current['daysLeft'] as num?)?.toInt() ?? 0;
    if (total <= 0) return 1;
    return (1 - (left / total)).clamp(0, 1);
  }

  Widget _miniStat(RepwiseColorSet c, String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: c.muted, fontSize: 12)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<MemberDetailCubit, MemberDetailState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<MemberDetailCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<MemberDetailCubit>();
        final data = state.data;
        final m = data != null ? (data['member'] as Map).cast<String, dynamic>() : null;
        final memberships = data != null ? (data['memberships'] as List?) ?? [] : [];
        final invoices = data != null ? (data['invoices'] as List?) ?? [] : [];
        final currentMembership = memberships.where((x) => (x as Map)['status'] == 'active' || x['status'] == 'frozen').cast<Map>().firstOrNull;
        final current = m != null ? (m['current'] as Map?)?.cast<String, dynamic>() : null;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) Navigator.of(context).pop(state.changed);
          },
          child: Scaffold(
            appBar: AppBar(
              actions: [
                if (m != null)
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () async {
                      final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EditMemberSheet(member: m)));
                      if (changed == true) {
                        cubit.markChanged();
                        cubit.load();
                      }
                    },
                  ),
                if (m != null)
                  PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'pin') _resetPin(context);
                      if (v == 'archive') _archive(context);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'pin', child: Text('Reset PIN')),
                      PopupMenuItem(value: 'archive', child: Text('Archive')),
                    ],
                  ),
              ],
            ),
            body: state.error != null
                ? Center(child: Text(state.error!, style: TextStyle(color: c.danger)))
                : m == null
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Row(
                            children: [
                              InitialsAvatar(name: m['name']?.toString() ?? '', size: 56),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(m['name']?.toString() ?? '', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                                    Text('${m['code'] ?? ''} · ${phoneIN((m['phone'] ?? '').toString())}', style: TextStyle(color: c.muted)),
                                    const SizedBox(height: 6),
                                    Wrap(spacing: 6, children: [
                                      if (current != null) StatusBadge.fromStatus(current['status']?.toString() ?? ''),
                                      if (current?['planName'] != null) StatusBadge(label: current!['planName'].toString(), tone: BadgeTone.frozen),
                                    ]),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          QuickActionRow(actions: [
                            QuickAction(label: 'Call', icon: Icons.call_outlined, onTap: () => launchUrl(Uri.parse('tel:${m['phone']}'))),
                            QuickAction(label: 'WhatsApp', icon: Icons.chat_outlined, onTap: () => showSendAlertSheet(context, member: m, currentMembership: current)),
                            QuickAction(label: 'Renew', icon: Icons.autorenew, onTap: () => _freezeOrRenewCurrent(context, null)),
                            QuickAction(label: currentMembership?['status'] == 'frozen' ? 'Unfreeze' : 'Freeze', icon: Icons.ac_unit, onTap: () => _freezeOrRenewCurrent(context, currentMembership)),
                          ]),
                          if (current != null) ...[
                            const SizedBox(height: 16),
                            GradientHeroCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    const Expanded(child: Text('CURRENT PLAN', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 0.5))),
                                    if (current['daysLeft'] != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(color: RepwiseColors.lime, borderRadius: BorderRadius.circular(999)),
                                        child: Text('${current['daysLeft']} days left', style: const TextStyle(color: RepwiseColors.plum, fontWeight: FontWeight.w800, fontSize: 12)),
                                      ),
                                  ]),
                                  const SizedBox(height: 8),
                                  Text(current['planName']?.toString() ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                                  Text('${formatDate(current['start'] as String?)} → ${formatDate(current['end'] as String?)}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                                  const SizedBox(height: 12),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: _planProgress(current),
                                      minHeight: 8,
                                      backgroundColor: Colors.white24,
                                      valueColor: const AlwaysStoppedAnimation(RepwiseColors.lime),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Row(children: [
                            _miniStat(c, 'Dues', inr(((m['due'] ?? 0) as num) / 100)),
                            const SizedBox(width: 8),
                            _miniStat(c, 'Check-in PIN', m['pinSet'] == true ? '••••' : 'Not set'),
                          ]),
                          const SizedBox(height: 16),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => BlocProvider.value(value: cubit, child: const MemberDocumentsScreen())),
                            ),
                            icon: const Icon(Icons.folder_outlined),
                            label: Text('Documents & measurements (${((data?['attachments'] as List?)?.length ?? 0) + ((data?['measurements'] as List?)?.length ?? 0)})'),
                          ),
                          const SizedBox(height: 20),
                          Text('Recent invoices', style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          if (invoices.isEmpty) const EmptyRow('No invoices yet.'),
                          ...invoices.take(5).map((inv) {
                            final iv = (inv as Map).cast<String, dynamic>();
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                              child: ListTile(
                                leading: Icon(Icons.description_outlined, color: c.accent),
                                title: Text(iv['number']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text(formatDate(iv['date'] as String?)),
                                trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                                  Text(inr(((iv['total'] ?? 0) as num) / 100), style: const TextStyle(fontWeight: FontWeight.w800)),
                                  StatusBadge.fromStatus(iv['status']?.toString() ?? ''),
                                ]),
                              ),
                            );
                          }),
                          const SizedBox(height: 20),
                          Text('Membership history', style: Theme.of(context).textTheme.titleMedium),
                          if (memberships.isEmpty) const EmptyRow('No plans sold yet.'),
                          ...memberships.map((ms) {
                            final mm = (ms as Map).cast<String, dynamic>();
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(((mm['plan'] as Map?)?['name'] ?? '').toString()),
                              subtitle: Text('${formatDate(mm['start'] as String?)} → ${formatDate(mm['end'] as String?)}'),
                              trailing: StatusBadge.fromStatus(mm['status']?.toString() ?? ''),
                            );
                          }),
                        ],
                      ),
          ),
        );
      },
    );
  }
}
