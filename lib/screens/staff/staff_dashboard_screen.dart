import 'package:flutter/material.dart';
import '../../core/api_error.dart';
import '../../format.dart' show inr, formatTime;
import '../../staff_api_client.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'staff_member_detail_screen.dart';
import 'staff_session.dart';

/// "Today" dashboard — mirrors the mockup pack: greeting header, a dark
/// collections hero with a live pill, a 2x2 stat grid, a "Needs you today"
/// actionable list, recent check-ins, and a floating "+ Admission" action.
/// Backed by GET /insights/dashboard.
class StaffDashboardScreen extends StatefulWidget {
  const StaffDashboardScreen({super.key});
  @override
  State<StaffDashboardScreen> createState() => _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends State<StaffDashboardScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    StaffSession.instance.selectedBranchId.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    StaffSession.instance.selectedBranchId.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/insights/dashboard');
      if (mounted) setState(() => _data = r);
    } on ApiError catch (e) {
      if (!mounted) return;
      if (_data == null) {
        setState(() => _error = e.message);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading && _data == null) return const Center(child: CircularProgressIndicator());
    if (_error != null && _data == null) return Center(child: Text(_error!, style: TextStyle(color: c.danger)));
    final d = _data!;
    final dues = (d['dues'] as Map?) ?? {};
    final checkins = (d['checkins'] as Map?) ?? {};
    final collected = (d['collected'] as Map?) ?? {};
    final todayByMethod = (d['todayByMethod'] as Map?) ?? {};
    final finance = d['finance'] == true;
    final recent = (checkins['recent'] as List?) ?? [];
    final expiring = (d['expiring'] as List?) ?? [];
    final expired = (d['expired'] as List?) ?? [];
    final leadsDue = (d['leadsDue'] as List?) ?? [];
    final needsToday = [...expiring, ...expired].take(5).toList();
    final name = StaffSession.instance.user?.name.split(' ').first ?? '';

    return Scaffold(
      // No FAB here — Admission is reached from the Members tab instead, so
      // nothing floats over this page's "Needs you today" row actions.
      body: Column(
        children: [
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(StaffSession.instance.gym?.name ?? '', style: TextStyle(color: c.muted, fontSize: 13, fontWeight: FontWeight.w600)),
                      Text('$_greeting${name.isNotEmpty ? ', $name' : ''}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            GradientHeroCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(child: Text('TODAY\'S COLLECTIONS', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 0.5))),
                      if (finance)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: RepwiseColors.lime, borderRadius: BorderRadius.circular(999)),
                          child: const Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.circle, size: 6, color: RepwiseColors.plum),
                            SizedBox(width: 5),
                            Text('Live', style: TextStyle(color: RepwiseColors.plum, fontWeight: FontWeight.w800, fontSize: 12)),
                          ]),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(finance ? inr(((collected['today'] ?? 0) as num) / 100) : '—', style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 10),
                  Row(
                    children: ['upi', 'cash', 'card'].map((m) {
                      final amt = ((todayByMethod[m] ?? 0) as num) / 100;
                      return Padding(
                        padding: const EdgeInsets.only(right: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m[0].toUpperCase() + m.substring(1), style: const TextStyle(color: Colors.white60, fontSize: 12)),
                            Text(inr(amt), style: const TextStyle(fontWeight: FontWeight.w800)),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.3,
              children: [
                MetricTile(label: 'Checked in today', value: '${checkins['count'] ?? 0}', icon: Icons.login_outlined, tint: c.ok),
                MetricTile(label: 'Expiring in 7 days', value: '${expiring.length}', icon: Icons.hourglass_bottom, tint: c.warn),
                MetricTile(label: 'Pending dues', value: inr(((dues['total'] ?? 0) as num) / 100), danger: (dues['count'] ?? 0) > 0, icon: Icons.account_balance_wallet_outlined, footer: '${dues['count'] ?? 0} members'),
                MetricTile(label: 'Open leads', value: '${leadsDue.length}', icon: Icons.person_add_alt_outlined),
              ],
            ),
            if (needsToday.isNotEmpty) ...[
              const SizedBox(height: 24),
              Row(children: [
                const Expanded(child: Text('Needs you today', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                CircleAvatar(radius: 12, backgroundColor: c.surface2, child: Text('${needsToday.length}', style: TextStyle(fontSize: 12, color: c.ink, fontWeight: FontWeight.w700))),
              ]),
              const SizedBox(height: 10),
              ...needsToday.map((e) {
                final m = (e as Map).cast<String, dynamic>();
                final isExpired = (m['current'] as Map?)?['status'] == 'expired';
                final name = (m['name'] ?? '').toString();
                final daysLeft = m['daysLeft'] as int?;
                void openMember() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StaffMemberDetailScreen(memberId: m['_id'].toString()))).then((_) => _load());
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: openMember,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          InitialsAvatar(name: name, size: 38),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(
                                  isExpired ? 'Expired ${daysLeft != null ? '${-daysLeft}' : ''} days ago' : 'Ends in ${daysLeft ?? '—'} days',
                                  style: TextStyle(color: c.muted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: isExpired ? c.surface2 : c.accent, foregroundColor: isExpired ? c.ink : Colors.white, minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 14)),
                            onPressed: openMember,
                            child: Text(isExpired ? 'Renew' : 'Remind'),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
            const SizedBox(height: 24),
            const Text('Recent check-ins', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            if (recent.isEmpty) const EmptyRow('No check-ins yet today.'),
            ...recent.map((e) {
              final row = (e as Map).cast<String, dynamic>();
              final member = (row['member'] as Map?)?.cast<String, dynamic>();
              final name = (row['memberName'] ?? '').toString();
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                child: Row(
                  children: [
                    InitialsAvatar(name: name, size: 38),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                          if (member != null) Text((member['planName'] ?? '').toString(), style: TextStyle(color: c.muted, fontSize: 12)),
                        ],
                      ),
                    ),
                    Text(formatTime(row['at'] as String?), style: TextStyle(color: c.muted, fontSize: 12)),
                  ],
                ),
              );
            }),
            const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
