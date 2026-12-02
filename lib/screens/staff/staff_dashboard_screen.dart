import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/share_links.dart';
import '../../format.dart' show inr, formatTime, formatDate, ago;
import '../../theme.dart';
import '../../widgets/common.dart';
import 'automations/automations_screen.dart';
import 'billing/record_payment_screen.dart';
import 'dashboard_cubit.dart';
import 'dashboard_repository.dart';
import 'equipment/equipment_detail_screen.dart';
import 'leads/lead_detail_sheet.dart';
import 'members/renew_plan_screen.dart';
import 'staff_checkin_screen.dart';
import 'staff_member_detail_screen.dart';
import 'staff_session.dart';

// "Done for you today" rule-name labels — mirrors web's page.tsx RULE_NAMES.
const _ruleNames = {
  'renewal-7': 'renewal reminders (7 days)',
  'renewal-3': 'renewal reminders (3 days)',
  'renewal-0': 'plan-ends-today notes',
  'expired-3': 'win-back messages',
  'dues': 'dues reminders',
  'inactive-7': 'check-ins with quiet members',
  'birthday': 'birthday wishes',
  'lead-trial': 'trial follow-ups',
  'owner-summary': 'owner summary',
};

/// "Today" dashboard — mirrors the mockup: greeting header, a dark
/// collections hero with a live pill, a 2x2 stat grid, a tabbed "Needs you
/// today" actionable list (Renewals/Lapsed/Dues/Quiet/Leads), equipment
/// alerts and a "done for you today" automations summary, plus recent
/// check-ins. Backed by GET /insights/dashboard. Bloc/Cubit-converted.
/// 30s auto-refresh mirrors web's refetchInterval.
class StaffDashboardScreen extends StatelessWidget {
  const StaffDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => DashboardCubit(const DashboardRepository())
        ..load()
        ..startAutoRefresh(),
      child: const _DashboardView(),
    );
  }
}

String _greeting() {
  final h = DateTime.now().hour;
  if (h < 12) return 'Good morning';
  if (h < 17) return 'Good afternoon';
  return 'Good evening';
}

String _firstName(String name) => name.isEmpty ? '' : name.split(' ').first;

class _DashboardView extends StatelessWidget {
  const _DashboardView();

  void _remind(Map<String, dynamic> m, String tab) {
    final phone = (m['phone'] ?? '').toString();
    final first = _firstName((m['name'] ?? '').toString());
    final current = (m['current'] as Map?)?.cast<String, dynamic>();
    final daysLeft = m['daysLeft'] as int?;
    final String text;
    if (tab == 'atRisk') {
      text = 'Hi $first, we missed you at the gym this week. Everything okay?';
    } else if (tab == 'dues') {
      text = 'Hi $first, a balance of ${inr(((m['due'] ?? 0) as num) / 100)} is pending. You can pay by UPI or at the desk.';
    } else {
      final ended = daysLeft != null && daysLeft < 0;
      text = 'Hi $first, your ${current?['planName'] ?? ''} plan ${ended ? 'ended' : 'ends'} on ${formatDate(current?['end'] as String?)}. Shall we renew it for you?';
    }
    launchUrl(Uri.parse(waLink(phone, text)), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<DashboardCubit, DashboardState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<DashboardCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<DashboardCubit>();
        if (state.loading && state.data == null) return const Center(child: CircularProgressIndicator());
        if (state.error != null && state.data == null) return Center(child: Text(state.error!, style: TextStyle(color: c.danger)));
        final d = state.data!;
        final dues = (d['dues'] as Map?) ?? {};
        final members = (d['members'] as Map?) ?? {};
        final checkins = (d['checkins'] as Map?) ?? {};
        final collected = (d['collected'] as Map?) ?? {};
        final todayByMethod = (d['todayByMethod'] as Map?) ?? {};
        final finance = d['finance'] == true;
        final recent = (checkins['recent'] as List?) ?? [];
        final expiring = (d['expiring'] as List?) ?? [];
        final expired = (d['expired'] as List?) ?? [];
        final atRisk = (d['atRisk'] as List?) ?? [];
        final leadsDue = (d['leadsDue'] as List?) ?? [];
        final equipmentAlerts = (d['equipmentAlerts'] as List?) ?? [];
        final automation = (d['automation'] as Map?)?.cast<String, dynamic>() ?? {};
        final blocked = (checkins['blocked'] as num?)?.toInt() ?? 0;
        final canCollect = StaffSession.instance.can('billing.collect');
        final name = StaffSession.instance.user?.name.split(' ').first ?? '';

        final counts = {
          'expiring': expiring.length,
          'expired': expired.length,
          if (canCollect) 'dues': state.duesItems.length,
          'atRisk': atRisk.length,
          'leads': leadsDue.length,
        };
        final tabKeys = counts.keys.toList();
        final tabLabels = {'expiring': 'Renewals', 'expired': 'Lapsed', 'dues': 'Dues', 'atRisk': 'Quiet', 'leads': 'Leads'};
        final needsTab = tabKeys.contains(state.needsTab) ? state.needsTab : 'expiring';
        final selectedIndex = tabKeys.indexOf(needsTab).clamp(0, tabKeys.length - 1);
        final totalNeeds = counts.values.fold<int>(0, (s, v) => s + v);

        return Scaffold(
          body: Column(
            children: [
              if (state.loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: cubit.load,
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
                                Text('${_greeting()}${name.isNotEmpty ? ', $name' : ''}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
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
                          GestureDetector(
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StaffCheckinScreen())),
                            child: MetricTile(
                              label: 'Checked in today',
                              value: '${checkins['count'] ?? 0}',
                              icon: Icons.login_outlined,
                              tint: c.ok,
                              footer: '${members['active'] ?? 0} active · ${blocked > 0 ? '$blocked stopped at door' : '0 stopped at door'}',
                              danger: blocked > 0,
                            ),
                          ),
                          MetricTile(
                            label: 'Expiring in 7 days',
                            value: '${expiring.length}',
                            icon: Icons.hourglass_bottom,
                            tint: c.warn,
                            footer: automation['ready'] != null ? '${automation['ready']} WhatsApp ready to send' : null,
                          ),
                          MetricTile(
                            label: 'Pending dues',
                            value: inr(((dues['total'] ?? 0) as num) / 100),
                            danger: (dues['count'] ?? 0) > 0,
                            icon: Icons.account_balance_wallet_outlined,
                            footer: '${dues['count'] ?? 0} members',
                          ),
                          MetricTile(label: 'Open leads', value: '${leadsDue.length}', icon: Icons.person_add_alt_outlined),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Row(children: [
                        const Expanded(child: Text('Needs you today', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                        CircleAvatar(radius: 12, backgroundColor: totalNeeds > 0 ? c.dangerSoft : c.okSoft, child: Text('$totalNeeds', style: TextStyle(fontSize: 12, color: totalNeeds > 0 ? c.danger : c.ok, fontWeight: FontWeight.w700))),
                      ]),
                      const SizedBox(height: 10),
                      PillTabs(
                        labels: tabKeys.map((k) => '${tabLabels[k]} ${counts[k]}').toList(),
                        selected: selectedIndex,
                        onChanged: (i) => cubit.setNeedsTab(tabKeys[i]),
                      ),
                      const SizedBox(height: 10),
                      ..._needsList(context, c, cubit, needsTab, expiring, expired, atRisk, leadsDue, state.duesItems),
                      if (state.churnRisk.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _churnRiskCard(context, c, state.churnRisk),
                      ],
                      if ((d['trainerSnapshot'] as List?)?.isNotEmpty == true) ...[
                        const SizedBox(height: 16),
                        _trainerCard(context, c, (d['trainerSnapshot'] as List)),
                      ],
                      if (StaffSession.instance.can('equipment.read')) ...[
                        const SizedBox(height: 24),
                        _equipmentCard(context, c, equipmentAlerts),
                      ],
                      if (StaffSession.instance.can('messages.send')) ...[
                        const SizedBox(height: 16),
                        _doneForYouCard(context, c, automation),
                      ],
                      const SizedBox(height: 24),
                      const Text('Recent check-ins', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      if (recent.isEmpty) const EmptyRow('No check-ins yet today.'),
                      ...recent.map((e) {
                        final row = (e as Map).cast<String, dynamic>();
                        final member = (row['member'] as Map?)?.cast<String, dynamic>();
                        final memberName = (row['memberName'] ?? '').toString();
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                          child: Row(
                            children: [
                              InitialsAvatar(name: memberName, size: 38),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(memberName, style: const TextStyle(fontWeight: FontWeight.w700)),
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
      },
    );
  }

  List<Widget> _needsList(
    BuildContext context,
    RepwiseColorSet c,
    DashboardCubit cubit,
    String tab,
    List<dynamic> expiring,
    List<dynamic> expired,
    List<dynamic> atRisk,
    List<dynamic> leadsDue,
    List<dynamic> duesItems,
  ) {
    if (tab == 'leads') {
      if (leadsDue.isEmpty) return [const EmptyRow('No follow-ups due.')];
      return leadsDue.take(12).map((e) {
        final l = (e as Map).cast<String, dynamic>();
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
          child: InkWell(
            onTap: () => showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => LeadDetailSheet(lead: l)).then((_) => cubit.load()),
            child: Row(children: [
              Container(width: 38, height: 38, decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle), child: Icon(Icons.calendar_today, size: 16, color: c.accent)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text('${l['interest'] ?? l['source'] ?? ''} · due ${formatDate(l['followUpOn'] as String?)}', style: TextStyle(color: c.muted, fontSize: 12)),
                  ],
                ),
              ),
              IconButton(icon: Icon(Icons.call_outlined, size: 18, color: c.ink2), onPressed: () => launchUrl(Uri.parse('tel:${l['phone']}'))),
            ]),
          ),
        );
      }).toList();
    }

    final list = tab == 'dues' ? duesItems : tab == 'expiring' ? expiring : tab == 'expired' ? expired : atRisk;
    if (list.isEmpty) {
      final empty = {
        'expiring': 'No plans ending this week.',
        'expired': 'Nobody lapsed in the last 30 days.',
        'dues': 'No pending dues.',
        'atRisk': 'Every active member visited in the last 10 days.',
      }[tab]!;
      return [EmptyRow(empty)];
    }

    return list.take(12).map((e) {
      final m = (e as Map).cast<String, dynamic>();
      final current = (m['current'] as Map?)?.cast<String, dynamic>();
      final memberName = (m['name'] ?? '').toString();
      final daysLeft = m['daysLeft'] as int?;
      void openMember() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StaffMemberDetailScreen(memberId: m['_id'].toString()))).then((_) => cubit.load());
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: openMember,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    InitialsAvatar(name: memberName, size: 38),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(memberName, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(
                            tab == 'atRisk'
                                ? 'Last visit ${ago(m['lastCheckInAt'] as String?)} · ${current?['planName'] ?? ''}'
                                : tab == 'dues'
                                    ? '${m['code'] ?? ''} · ${m['phone'] ?? ''}'
                                    : '${current?['planName'] ?? ''} · ${daysLeft != null ? (daysLeft < 0 ? '${-daysLeft}d overdue' : '$daysLeft d left') : '—'}',
                            style: TextStyle(color: c.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    if (tab == 'dues')
                      Text(inr(((m['due'] ?? 0) as num) / 100), style: TextStyle(color: c.danger, fontWeight: FontWeight.w800, fontSize: 15))
                    else
                      StatusBadge.fromStatus(current?['status']?.toString() ?? ''),
                  ],
                ),
                const SizedBox(height: 8),
                Row(children: [
                  OutlinedButton.icon(
                    onPressed: () => _remind(m, tab),
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 32), foregroundColor: c.ok, side: BorderSide(color: c.ok.withValues(alpha: 0.4))),
                    icon: const Icon(Icons.chat_outlined, size: 14),
                    label: const Text('Remind', style: TextStyle(fontSize: 12)),
                  ),
                  const Spacer(),
                  if ((tab == 'expiring' || tab == 'expired') && StaffSession.instance.can('billing.collect'))
                    TextButton(
                      onPressed: () async {
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RenewPlanScreen(memberId: m['_id'].toString())));
                        cubit.load();
                      },
                      child: const Text('Renew'),
                    ),
                  if (tab == 'dues')
                    TextButton(
                      onPressed: () async {
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecordPaymentScreen(memberId: m['_id'].toString(), memberName: memberName)));
                        cubit.load();
                      },
                      child: const Text('Collect'),
                    ),
                ]),
              ],
            ),
          ),
        ),
      );
    }).toList();
  }

  Widget _churnRiskCard(BuildContext context, RepwiseColorSet c, List<dynamic> items) {
    const riskTone = {'high': BadgeTone.expired, 'moderate': BadgeTone.expiring, 'low': BadgeTone.none};
    const riskLabel = {'high': 'High risk', 'moderate': 'Moderate', 'low': 'Low risk'};
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Drop-off risk', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          Text('Ranked by how quiet, overdue or soon-to-lapse they are', style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 10),
          ...items.take(6).map((e) {
            final m = (e as Map).cast<String, dynamic>();
            final name = (m['name'] ?? '').toString();
            final phone = (m['phone'] ?? '').toString();
            final band = (m['band'] ?? 'low').toString();
            final reasons = ((m['reasons'] as List?) ?? []).join(' · ');
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StaffMemberDetailScreen(memberId: m['_id'].toString()))),
                        child: Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13), overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    StatusBadge(label: riskLabel[band] ?? band, tone: riskTone[band] ?? BadgeTone.none),
                  ]),
                  if (reasons.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(reasons, style: TextStyle(color: c.muted, fontSize: 11), overflow: TextOverflow.ellipsis)),
                  if (phone.isNotEmpty)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => launchUrl(
                          Uri.parse(waLink(phone, 'Hi ${name.split(' ').first}, just checking in — everything okay? Let us know if we can help with anything.')),
                          mode: LaunchMode.externalApplication,
                        ),
                        icon: Icon(Icons.chat_outlined, size: 14, color: c.ok),
                        label: Text('Follow up', style: TextStyle(color: c.ok, fontSize: 12)),
                      ),
                    ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _trainerCard(BuildContext context, RepwiseColorSet c, List<dynamic> items) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Trainers today', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          Text('Assigned members checked in so far', style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 10),
          ...items.map((e) {
            final t = (e as Map).cast<String, dynamic>();
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(child: Text(t['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                Text('${t['checkedInToday'] ?? 0} / ${t['assigned'] ?? 0}', style: TextStyle(color: c.ink2, fontWeight: FontWeight.w700)),
              ]),
            );
          }),
        ],
      ),
    );
  }

  Widget _equipmentCard(BuildContext context, RepwiseColorSet c, List<dynamic> items) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.fitness_center, size: 18, color: c.muted),
            const SizedBox(width: 8),
            const Expanded(child: Text('Floor & equipment', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
          ]),
          const SizedBox(height: 10),
          if (items.isEmpty)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: c.okSoft, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
              child: Text('Every machine is serviced and in good shape.', style: TextStyle(color: c.ok, fontSize: 13)),
            )
          else
            ...items.take(4).map((e) {
              final m = (e as Map).cast<String, dynamic>();
              final needsAttention = m['reason'] == 'needs_attention';
              return InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EquipmentDetailScreen(id: m['_id'].toString()))),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
                  child: Row(children: [
                    Icon(Icons.build_outlined, size: 16, color: needsAttention ? c.danger : c.warn),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          Text(
                            needsAttention ? 'Flagged — needs attention' : 'Service due ${formatDate(m['nextServiceDue'] as String?)}',
                            style: TextStyle(color: needsAttention ? c.danger : c.warn, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ]),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _doneForYouCard(BuildContext context, RepwiseColorSet c, Map<String, dynamic> automation) {
    final byRule = (automation['byRule'] as Map?)?.cast<String, dynamic>() ?? {};
    final ready = (automation['ready'] as num?)?.toInt() ?? 0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(child: Text('Done for you today', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
            Icon(Icons.hub_outlined, size: 18, color: c.muted),
          ]),
          const SizedBox(height: 10),
          if (byRule.isEmpty)
            Text('Reminders run every 30 minutes between 9 AM and 9 PM. Nothing was due yet today.', style: TextStyle(color: c.muted, fontSize: 13))
          else
            ...byRule.entries.map((e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    SizedBox(width: 28, child: Text('${e.value}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w800))),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_ruleNames[e.key] ?? e.key.toString(), style: TextStyle(color: c.muted, fontSize: 13))),
                  ]),
                )),
          if (ready > 0) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AutomationsScreen())),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: c.warnSoft, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
                child: Row(children: [
                  Expanded(child: Text('$ready WhatsApp messages ready to send', style: TextStyle(color: c.warn, fontSize: 13))),
                  Text('Send', style: TextStyle(color: c.warn, fontWeight: FontWeight.w700, fontSize: 13)),
                ]),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
