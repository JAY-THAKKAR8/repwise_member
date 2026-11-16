import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/api_error.dart';
import '../../format.dart';
import '../../staff_api_client.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'checkin/kiosk_screen.dart';
import 'checkin/qr_tab.dart';
import 'members/admission_screen.dart';
import 'staff_billing_screen.dart';
import 'staff_member_detail_screen.dart';
import 'staff_members_screen.dart';
import 'staff_session.dart';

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

class _DeskCheckinTab extends StatefulWidget {
  const _DeskCheckinTab();
  @override
  State<_DeskCheckinTab> createState() => _StaffCheckinScreenState();
}

class _StaffCheckinScreenState extends State<_DeskCheckinTab> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  Map<String, dynamic>? _found;
  String? _confirmToken;
  String? _banner;
  bool _bannerIsError = false;
  List<dynamic> _items = [];
  int _inside = 0;
  String? _error;
  bool _loading = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    StaffSession.instance.selectedBranchId.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    StaffSession.instance.selectedBranchId.removeListener(_load);
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/checkin/today');
      if (mounted) {
        setState(() {
          _items = (r['items'] as List?) ?? [];
          _inside = (r['inside'] as int?) ?? 0;
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearchChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(q));
  }

  Future<void> _search(String q) async {
    setState(() {
      _banner = null;
      _confirmToken = null;
    });
    if (q.trim().isEmpty) {
      setState(() => _found = null);
      return;
    }
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/members/search', query: {'q': q.trim()});
      final items = (r['items'] as List?) ?? [];
      if (mounted) setState(() => _found = items.isNotEmpty ? (items.first as Map).cast<String, dynamic>() : null);
    } on ApiError catch (_) {}
  }

  Future<void> _checkIn() async {
    final member = _found;
    if (member == null) return;
    setState(() => _submitting = true);
    try {
      final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/checkin', {'memberId': member['_id'], 'method': 'desk'});
      if (r['action'] == 'checkout_confirm') {
        setState(() {
          _confirmToken = r['confirmToken'] as String?;
          _banner = '${member['name']} is already inside — tap Check out to close their visit.';
          _bannerIsError = false;
        });
      } else {
        setState(() {
          _banner = 'Allowed — plan active, checked in.';
          _bannerIsError = false;
        });
      }
      await _load();
    } on ApiError catch (e) {
      setState(() {
        _banner = e.message;
        _bannerIsError = true;
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _checkOut() async {
    if (_confirmToken == null) return;
    setState(() => _submitting = true);
    try {
      await StaffApiClient.instance.post('/checkin/checkout', {'confirmToken': _confirmToken});
      setState(() {
        _banner = 'Checked out.';
        _confirmToken = null;
      });
      await _load();
    } on ApiError catch (e) {
      setState(() {
        _banner = e.message;
        _bannerIsError = true;
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListView(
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
                    Text(_loading ? 'Loading…' : 'Desk ready · $_inside inside now', style: TextStyle(color: c.ok, fontWeight: FontWeight.w700, fontSize: 13)),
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
        if (_found != null) ...[
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: _bannerIsError ? c.dangerSoft : c.okSoft,
              borderRadius: BorderRadius.circular(RepwiseRadius.md),
              border: Border.all(color: _bannerIsError ? c.danger.withValues(alpha: 0.3) : c.ok.withValues(alpha: 0.3)),
            ),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_banner != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(children: [
                      Icon(_bannerIsError ? Icons.error_outline : Icons.check_circle_outline, size: 16, color: _bannerIsError ? c.danger : c.ok),
                      const SizedBox(width: 6),
                      Expanded(child: Text(_banner!, style: TextStyle(color: _bannerIsError ? c.danger : c.ok, fontWeight: FontWeight.w700, fontSize: 13))),
                    ]),
                  ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md)),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          InitialsAvatar(name: _found!['name']?.toString() ?? '', size: 48),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_found!['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                                Text('${_found!['code'] ?? ''} · ${phoneIN((_found!['phone'] ?? '').toString())}', style: TextStyle(color: c.muted, fontSize: 12)),
                              ],
                            ),
                          ),
                          DaysLeftRing(daysLeft: _found!['daysLeft'] as int?, size: 56),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(children: [
                        _miniStat(c, 'Plan', (_found!['current'] as Map?)?['planName']?.toString() ?? '—'),
                        const SizedBox(width: 8),
                        _miniStat(c, 'Ends', formatDate((_found!['current'] as Map?)?['end'] as String?)),
                        const SizedBox(width: 8),
                        _miniStat(c, 'Due', inr(((_found!['due'] ?? 0) as num) / 100)),
                      ]),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _submitting ? null : _checkIn,
                            child: _submitting && _confirmToken == null ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Check in'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: (_confirmToken != null && !_submitting) ? _checkOut : null,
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
          const Expanded(child: Text('At the door today', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
          Text('Pull to refresh', style: TextStyle(color: c.muted, fontSize: 12)),
        ]),
        const SizedBox(height: 8),
        if (_loading)
          const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Center(child: CircularProgressIndicator()))
        else if (_error != null)
          Center(child: Text(_error!, style: TextStyle(color: c.danger)))
        else if (_items.isEmpty)
          const EmptyRow('No one has checked in yet today.')
        else
          ..._items.map((e) {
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
