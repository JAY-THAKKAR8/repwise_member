import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api_error.dart';
import '../../format.dart';
import '../../staff_api_client.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'members/edit_member_sheet.dart';
import 'members/membership_actions.dart';
import 'members/renew_plan_screen.dart';

/// Member detail — mirrors the mockup: header with status/plan badges, a
/// Call/WhatsApp/Renew/Freeze quick-action row, a dark current-plan hero with
/// a lime progress bar, mini-stats, and recent invoices. Backed by GET /members/:id.
class StaffMemberDetailScreen extends StatefulWidget {
  final String memberId;
  const StaffMemberDetailScreen({super.key, required this.memberId});
  @override
  State<StaffMemberDetailScreen> createState() => _StaffMemberDetailScreenState();
}

class _StaffMemberDetailScreenState extends State<StaffMemberDetailScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/members/${widget.memberId}');
      if (mounted) setState(() => _data = r);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _resetPin() async {
    try {
      final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/members/${widget.memberId}/pin');
      if (mounted) {
        showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('New PIN'),
            content: Text('PIN: ${r['pin']}\n\nShare this with the member.'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
          ),
        );
      }
      _changed = true;
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _archive() async {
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
    try {
      await StaffApiClient.instance.post('/members/${widget.memberId}/archive', {'archived': true, 'reason': reasonCtrl.text.trim()});
      _changed = true;
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _freezeOrRenewCurrent(Map? currentMembership) async {
    if (currentMembership == null) {
      final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => RenewPlanScreen(memberId: widget.memberId)));
      if (changed == true) {
        _changed = true;
        _load();
      }
      return;
    }
    final changed = await showMembershipActionDialog(context, membershipId: currentMembership['_id'].toString(), status: currentMembership['status'].toString());
    if (changed) {
      _changed = true;
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = _data;
    final m = data != null ? (data['member'] as Map).cast<String, dynamic>() : null;
    final memberships = data != null ? (data['memberships'] as List?) ?? [] : [];
    final invoices = data != null ? (data['invoices'] as List?) ?? [] : [];
    final currentMembership = memberships.where((x) => (x as Map)['status'] == 'active' || x['status'] == 'frozen').cast<Map>().firstOrNull;
    final current = m != null ? (m['current'] as Map?)?.cast<String, dynamic>() : null;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) Navigator.of(context).pop(_changed);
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
                    _changed = true;
                    _load();
                  }
                },
              ),
            if (m != null)
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'pin') _resetPin();
                  if (v == 'archive') _archive();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'pin', child: Text('Reset PIN')),
                  PopupMenuItem(value: 'archive', child: Text('Archive')),
                ],
              ),
          ],
        ),
        body: _error != null
            ? Center(child: Text(_error!, style: TextStyle(color: c.danger)))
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
                        QuickAction(label: 'WhatsApp', icon: Icons.chat_outlined, onTap: () => launchUrl(Uri.parse('https://wa.me/91${m['phone']}'), mode: LaunchMode.externalApplication)),
                        QuickAction(label: 'Renew', icon: Icons.autorenew, onTap: () => _freezeOrRenewCurrent(null)),
                        QuickAction(label: currentMembership?['status'] == 'frozen' ? 'Unfreeze' : 'Freeze', icon: Icons.ac_unit, onTap: () => _freezeOrRenewCurrent(currentMembership)),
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
}
