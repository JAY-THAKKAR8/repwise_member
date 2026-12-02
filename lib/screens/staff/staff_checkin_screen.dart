import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'checkin/checkin_cubit.dart';
import 'checkin/checkin_repository.dart';
import 'checkin/kiosk_screen.dart';
import 'checkin/qr_tab.dart';
import 'members/admission_screen.dart';
import 'staff_billing_screen.dart';
import 'staff_member_detail_screen.dart';
import 'staff_members_screen.dart';

/// Today's door feed + a quick check-in by member code/phone, plus a QR-codes
/// tab (rotating/static QR, kiosk mode). Backed by apps/api/src/routes/checkin.ts.
class StaffCheckinScreen extends StatelessWidget {
  const StaffCheckinScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Material(color: context.colors.surface, child: const TabBar(tabs: [Tab(text: 'Desk'), Tab(text: 'QR codes')])),
          const Expanded(child: TabBarView(children: [_DeskCheckinTab(), QrTab()])),
        ],
      ),
    );
  }
}

/// Bloc/Cubit-converted.
class _DeskCheckinTab extends StatelessWidget {
  const _DeskCheckinTab();

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CheckinCubit(const CheckinRepository())..load(),
      child: const _DeskCheckinView(),
    );
  }
}

class _DeskCheckinView extends StatefulWidget {
  const _DeskCheckinView();
  @override
  State<_DeskCheckinView> createState() => _DeskCheckinViewState();
}

class _DeskCheckinViewState extends State<_DeskCheckinView> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => context.read<CheckinCubit>().search(q));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<CheckinCubit, CheckinState>(
      builder: (context, state) {
        final cubit = context.read<CheckinCubit>();
        return RefreshIndicator(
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
                      const Text('Desk check-in', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                      Row(children: [
                        Icon(Icons.circle, size: 8, color: c.ok),
                        const SizedBox(width: 6),
                        Text(state.loading ? 'Loading…' : (state.from == null ? 'Desk ready · ${state.inside} inside now' : 'Desk ready'), style: TextStyle(color: c.ok, fontWeight: FontWeight.w700, fontSize: 13)),
                      ]),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _searchCtrl,
              autofocus: false,
              onChanged: _onSearchChanged,
              decoration: const InputDecoration(hintText: 'Search name, phone or code', prefixIcon: Icon(Icons.search)),
            ),
            if (state.found != null) ...[
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: state.bannerIsError ? c.dangerSoft : c.okSoft,
                  borderRadius: BorderRadius.circular(RepwiseRadius.md),
                  border: Border.all(color: state.bannerIsError ? c.danger.withValues(alpha: 0.3) : c.ok.withValues(alpha: 0.3)),
                ),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (state.banner != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(children: [
                          Icon(state.bannerIsError ? Icons.error_outline : Icons.check_circle_outline, size: 16, color: state.bannerIsError ? c.danger : c.ok),
                          const SizedBox(width: 6),
                          Expanded(child: Text(state.banner!, style: TextStyle(color: state.bannerIsError ? c.danger : c.ok, fontWeight: FontWeight.w700, fontSize: 13))),
                        ]),
                      ),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md)),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              InitialsAvatar(name: state.found!['name']?.toString() ?? '', size: 48),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(state.found!['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                                    Text('${state.found!['code'] ?? ''} · ${phoneIN((state.found!['phone'] ?? '').toString())}', style: TextStyle(color: c.muted, fontSize: 12)),
                                  ],
                                ),
                              ),
                              DaysLeftRing(daysLeft: state.found!['daysLeft'] as int?, size: 56),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(children: [
                            _miniStat(c, 'Plan', (state.found!['current'] as Map?)?['planName']?.toString() ?? '—'),
                            const SizedBox(width: 8),
                            _miniStat(c, 'Ends', formatDate((state.found!['current'] as Map?)?['end'] as String?)),
                            const SizedBox(width: 8),
                            _miniStat(c, 'Due', inr(((state.found!['due'] ?? 0) as num) / 100)),
                          ]),
                          const SizedBox(height: 12),
                          Row(children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: state.submitting ? null : cubit.checkIn,
                                child: state.submitting && state.confirmToken == null ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Check in'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: (state.confirmToken != null && !state.submitting) ? cubit.checkOut : null,
                                child: const Text('Check out'),
                              ),
                            ),
                          ]),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            QuickActionRow(actions: [
              QuickAction(label: 'Admission', icon: Icons.person_add_alt_1, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdmissionScreen()))),
              QuickAction(label: 'Collect dues', icon: Icons.currency_rupee, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: const Text('Billing')), body: const StaffBillingScreen())))),
              QuickAction(label: 'Members', icon: Icons.people_outline, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: const Text('Members')), body: const StaffMembersScreen())))),
              QuickAction(label: 'Kiosk', icon: Icons.tablet_mac_outlined, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KioskScreen()))),
            ]),
            const SizedBox(height: 24),
            Row(children: [
              Expanded(child: Text(state.from == null ? 'At the door today' : 'Door log', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
              DateRangeButton(from: state.from, to: state.to, onChanged: (r) => cubit.setDateRange(r.from, r.to)),
            ]),
            const SizedBox(height: 8),
            if (state.loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Center(child: CircularProgressIndicator()))
            else if (state.error != null)
              Center(child: Text(state.error!, style: TextStyle(color: c.danger)))
            else if (state.items.isEmpty)
              const EmptyRow('No one has checked in yet today.')
            else
              ...state.items.map((e) {
                final row = (e as Map).cast<String, dynamic>();
                final blocked = row['result'] == 'blocked';
                final out = row['outAt'] != null;
                final tag = blocked ? 'NO' : (out ? 'OUT' : 'IN');
                final member = (row['member'] as Map?)?.cast<String, dynamic>();
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: StatusBadge(label: tag, tone: blocked ? BadgeTone.due : (out ? BadgeTone.expired : BadgeTone.active)),
                    title: Text((row['memberName'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(blocked ? (row['reason'] ?? '').toString() : (member != null ? '${member['planName'] ?? ''}' : ''), maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Text(formatTime(row['at'] as String?), style: TextStyle(color: c.muted, fontSize: 12)),
                    onTap: row['memberId'] != null ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StaffMemberDetailScreen(memberId: row['memberId'].toString()))) : null,
                  ),
                );
              }),
            const SizedBox(height: 16),
          ],
          ),
        );
      },
    );
  }

  Widget _miniStat(RepwiseColorSet c, String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: c.muted, fontSize: 11)),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13), overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}
