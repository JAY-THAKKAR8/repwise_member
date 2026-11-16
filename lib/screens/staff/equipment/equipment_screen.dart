import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'add_equipment_screen.dart';
import 'equipment_detail_screen.dart';

const equipmentCategories = ['cardio', 'strength_machine', 'free_weights', 'functional', 'recovery', 'other'];
const equipmentCategoryLabels = {'cardio': 'Cardio', 'strength_machine': 'Strength', 'free_weights': 'Free weights', 'functional': 'Functional', 'recovery': 'Recovery', 'other': 'Other'};
const equipmentStatuses = ['all', 'active', 'under_maintenance', 'retired'];
const _pageSize = 20;

/// Equipment inventory — mirrors the mockup: 3 colored KPI tiles (due for
/// service/under repair/AMC ending), category filter chips, icon-chip rows
/// with a status pill + due date, lime "Add equipment" FAB. Backed by equipment.ts.
class EquipmentScreen extends StatefulWidget {
  const EquipmentScreen({super.key});
  @override
  State<EquipmentScreen> createState() => _EquipmentScreenState();
}

class _EquipmentScreenState extends State<EquipmentScreen> {
  final _scroll = ScrollController();
  List<dynamic> _items = [];
  Map<String, dynamic> _summary = {};
  int _total = 0;
  String _category = '';
  String _search = '';
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;

  bool get _hasMore => _items.length < _total;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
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
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/equipment', query: {'category': _category, 'q': _search, 'page': 1, 'limit': _pageSize});
      final s = await StaffApiClient.instance.get<Map<String, dynamic>>('/equipment/summary');
      if (mounted) {
        setState(() {
          _items = (r['items'] as List?) ?? [];
          _total = (r['total'] as num?)?.toInt() ?? 0;
          _summary = s;
        });
      }
    } on ApiError catch (e) {
      if (!mounted) return;
      if (_items.isEmpty) {
        setState(() => _error = e.message);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _loading || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final nextPage = (_items.length ~/ _pageSize) + 1;
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/equipment', query: {'category': _category, 'q': _search, 'page': nextPage, 'limit': _pageSize});
      if (mounted) setState(() => _items = [..._items, ...((r['items'] as List?) ?? [])]);
    } on ApiError catch (_) {
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Only the very first load (no data to show yet) blocks the whole page —
    // a filter/search change afterwards keeps the header, FAB and current
    // list in place, with a thin progress line standing in for a full-screen
    // spinner wipe.
    if (_loading && _items.isEmpty && _error == null) return const Center(child: CircularProgressIndicator());
    if (_error != null && _items.isEmpty) return Center(child: Text(_error!, style: TextStyle(color: c.danger)));
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'equipment-fab',
        backgroundColor: RepwiseColors.lime,
        foregroundColor: RepwiseColors.plum,
        onPressed: () async {
          final added = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const AddEquipmentScreen()));
          if (added == true) _load();
        },
        icon: const Icon(Icons.add),
        label: const Text('Add equipment', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Column(
        children: [
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
          children: [
            const Text('Equipment', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
            Text('$_total assets · ${inr(((_summary['totalAssetValue'] ?? 0) as num) / 100)} value', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _statTile(c, c.warnSoft, c.warn, '${_summary['serviceOverdueCount'] ?? 0}', 'Due for service')),
              const SizedBox(width: 10),
              Expanded(child: _statTile(c, c.dangerSoft, c.danger, '${_summary['underMaintenanceCount'] ?? 0}', 'Under repair')),
              const SizedBox(width: 10),
              Expanded(child: _statTile(c, c.accentSoft, c.accent, '${_summary['expiringSoonCount'] ?? 0}', 'AMC ending')),
            ]),
            const SizedBox(height: 16),
            TextField(
              onChanged: (v) {
                _search = v;
                _load();
              },
              decoration: const InputDecoration(hintText: 'Search name, asset tag, serial…', prefixIcon: Icon(Icons.search)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  _categoryChip(c, '', 'All'),
                  ...equipmentCategories.map((cat) => _categoryChip(c, cat, equipmentCategoryLabels[cat]!)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_items.isEmpty) const EmptyRow('No equipment found.'),
            ..._items.map((e) {
              final m = (e as Map).cast<String, dynamic>();
              final overdue = (m['nextServiceDue'] ?? '').toString().isNotEmpty && (m['nextServiceDue'] as String).compareTo(DateTime.now().toIso8601String().substring(0, 10)) <= 0;
              final status = m['status']?.toString() ?? '';
              final (label, tone, dateLabel) = status == 'under_maintenance'
                  ? ('Under repair', BadgeTone.due, m['nextServiceDue'] != null ? 'Back ${formatDate(m['nextServiceDue'] as String?)}' : null)
                  : overdue
                      ? ('Service due', BadgeTone.expiring, 'Due ${formatDate(m['nextServiceDue'] as String?)}')
                      : status == 'retired'
                          ? ('Retired', BadgeTone.expired, null)
                          : ('Good', BadgeTone.active, m['nextServiceDue'] != null ? 'Service ${formatDate(m['nextServiceDue'] as String?)}' : null);
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                child: ListTile(
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
                    child: Icon(Icons.fitness_center, color: c.accent, size: 20),
                  ),
                  title: Text(m['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${m['assetTag'] ?? ''} · ${m['location'] ?? equipmentCategoryLabels[m['category']] ?? ''}'),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      StatusBadge(label: label, tone: tone),
                      if (dateLabel != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(dateLabel, style: TextStyle(color: c.muted, fontSize: 11))),
                    ],
                  ),
                  onTap: () async {
                    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EquipmentDetailScreen(id: m['_id'].toString())));
                    if (changed == true) _load();
                  },
                ),
              );
            }),
            if (_hasMore) const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryChip(RepwiseColorSet c, String value, String label) {
    final selected = _category == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        selected: selected,
        showCheckmark: false,
        selectedColor: RepwiseColors.plum,
        labelStyle: TextStyle(color: selected ? Colors.white : c.ink, fontSize: 14, fontWeight: FontWeight.w600),
        onSelected: (_) {
          setState(() => _category = value);
          _load();
        },
      ),
    );
  }

  Widget _statTile(RepwiseColorSet c, Color bg, Color fg, String value, String label) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(RepwiseRadius.md)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: fg)),
          const SizedBox(height: 2),
          // Fixed 2-line box so all three tiles stay the same height
          // regardless of whether their label wraps ("Due for service" vs "AMC ending").
          SizedBox(
            height: 32,
            child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg, height: 1.25)),
          ),
        ],
      ),
    );
  }
}
