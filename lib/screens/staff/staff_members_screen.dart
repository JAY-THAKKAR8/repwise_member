import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/api_error.dart';
import '../../format.dart';
import '../../staff_api_client.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'members/admission_screen.dart';
import 'staff_member_detail_screen.dart';
import 'staff_session.dart';

const memberStatusTabs = ['all', 'expiring', 'due', 'frozen', 'expired', 'archived'];
const memberStatusLabels = {'all': 'All', 'expiring': 'Expiring 7d', 'due': 'Dues', 'frozen': 'Frozen', 'expired': 'Expired', 'archived': 'Archived'};

/// Members list — mirrors the mockup: bold header + total/active subtitle,
/// pill search bar, solid-dark "All" chip + outlined count chips, status-pill
/// rows, lime "New admission" FAB. Backed by GET/POST /api/members.
class StaffMembersScreen extends StatefulWidget {
  const StaffMembersScreen({super.key});
  @override
  State<StaffMembersScreen> createState() => _StaffMembersScreenState();
}

class _StaffMembersScreenState extends State<StaffMembersScreen> {
  final _searchCtrl = TextEditingController();
  final _scroll = ScrollController();
  List<dynamic> _items = [];
  Map<String, dynamic> _counts = {};
  int _total = 0;
  String _status = 'all';
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;
  Timer? _debounce;
  bool _selecting = false;
  final Set<String> _selected = {};

  static const _pageSize = 20;
  bool get _hasMore => _items.length < _total;

  @override
  void initState() {
    super.initState();
    StaffSession.instance.selectedBranchId.addListener(_load);
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    StaffSession.instance.selectedBranchId.removeListener(_load);
    _scroll.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _load);
  }

  void _onScroll() {
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) _loadMore();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/members', query: {'q': _searchCtrl.text.trim(), 'status': _status, 'page': 1, 'limit': _pageSize});
      if (mounted) {
        setState(() {
          _items = (r['items'] as List?) ?? [];
          _counts = (r['counts'] as Map?)?.cast<String, dynamic>() ?? {};
          _total = (r['total'] as num?)?.toInt() ?? 0;
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _loading || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final nextPage = (_items.length ~/ _pageSize) + 1;
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/members', query: {'q': _searchCtrl.text.trim(), 'status': _status, 'page': nextPage, 'limit': _pageSize});
      if (mounted) setState(() => _items = [..._items, ...((r['items'] as List?) ?? [])]);
    } on ApiError catch (_) {
      // Silent — scrolling again retries.
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _bulkAction(bool archived) async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(archived ? 'Archive ${_selected.length} member(s)?' : 'Restore ${_selected.length} member(s)?'),
        content: TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm')),
        ],
      ),
    );
    if (confirmed != true || reasonCtrl.text.trim().length < 3) return;
    try {
      await StaffApiClient.instance.post('/members/archive-bulk', {'ids': _selected.toList(), 'archived': archived, 'reason': reasonCtrl.text.trim()});
      setState(() {
        _selecting = false;
        _selected.clear();
      });
      _load();
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      floatingActionButton: _selecting
          ? null
          : FloatingActionButton.extended(
              heroTag: 'members-fab',
              backgroundColor: RepwiseColors.lime,
              foregroundColor: RepwiseColors.plum,
              onPressed: () async {
                final added = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const AdmissionScreen()));
                if (added == true) _load();
              },
              icon: const Icon(Icons.add),
              label: const Text('New admission', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Members', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                      Text('$_total total · ${_counts['active'] ?? 0} active', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                IconButton.outlined(
                  icon: Icon(_selecting ? Icons.close : Icons.checklist),
                  onPressed: () => setState(() {
                    _selecting = !_selecting;
                    _selected.clear();
                  }),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchCtrl,
              onChanged: _onSearchChanged,
              decoration: const InputDecoration(hintText: 'Search by name, +91 phone or code', prefixIcon: Icon(Icons.search)),
            ),
          ),
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: memberStatusTabs.map((s) {
                final selected = _status == s;
                final count = _counts[s];
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(count != null ? '${memberStatusLabels[s]} $count' : memberStatusLabels[s]!, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: RepwiseColors.plum,
                    labelStyle: TextStyle(color: selected ? Colors.white : c.ink, fontSize: 14, fontWeight: FontWeight.w600),
                    onSelected: (_) {
                      setState(() => _status = s);
                      _load();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          if (_selecting && _selected.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Text('${_selected.length} selected'),
                  const Spacer(),
                  TextButton(onPressed: () => _bulkAction(true), child: const Text('Archive')),
                  TextButton(onPressed: () => _bulkAction(false), child: const Text('Restore')),
                ],
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(child: Text(_error!, style: TextStyle(color: c.danger)))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                          itemCount: _items.isEmpty ? 1 : _items.length + (_hasMore ? 1 : 0),
                          itemBuilder: (context, i) {
                            if (_items.isEmpty) return const EmptyRow('No members match this filter.');
                            if (i >= _items.length) {
                              return const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
                            }
                            final m = (_items[i] as Map).cast<String, dynamic>();
                            final id = (m['_id'] ?? '').toString();
                            final due = ((m['due'] ?? 0) as num) / 100;
                            final name = (m['name'] ?? '').toString();
                            final current = (m['current'] as Map?)?.cast<String, dynamic>();
                            final status = due > 0 ? 'due' : (current?['status']?.toString() ?? 'none');
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                leading: _selecting
                                    ? Checkbox(
                                        value: _selected.contains(id),
                                        onChanged: (v) => setState(() => v == true ? _selected.add(id) : _selected.remove(id)),
                                      )
                                    : InitialsAvatar(name: name),
                                title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text('${current?['planName'] ?? 'No plan'} · ${m['code'] ?? ''}'),
                                trailing: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    StatusBadge(label: due > 0 ? '${inr(due)} due' : _statusLabel(status), tone: StatusBadge.fromStatus(status).tone),
                                    if (current?['end'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('till ${formatDate(current!['end'] as String?)}', style: TextStyle(color: c.muted, fontSize: 11))),
                                  ],
                                ),
                                onTap: _selecting
                                    ? () => setState(() => _selected.contains(id) ? _selected.remove(id) : _selected.add(id))
                                    : () async {
                                        final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => StaffMemberDetailScreen(memberId: id)));
                                        if (changed == true) _load();
                                      },
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  String _statusLabel(String status) => switch (status) {
        'active' => 'Active',
        'expiring' => 'Ends tmrw',
        'frozen' => 'Frozen',
        'expired' => 'Expired',
        _ => 'No plan',
      };
}
