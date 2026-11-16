import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'plan_form_sheet.dart';

/// Plate colors for a membership plan (apps/api PLAN_COLORS) — a visual tag,
/// distinct from the semantic status colors in theme.dart.
const planColorSwatches = {
  'red': Color(0xFFD7263D),
  'blue': Color(0xFF2453FF),
  'yellow': Color(0xFFF2B705),
  'green': Color(0xFF1F9D55),
  'black': Color(0xFF1D2126),
  'white': Color(0xFFFFFFFF),
};

/// Plans — mirrors the mockup: PillTabs (Membership/Personal training), a full
/// left color-stripe per card, big bold price, chip row (duration/joining
/// fee/freeze days) and an on-sale/off pill footer. admin.ts /plans.
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key});
  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  List<dynamic> _items = [];
  String? _error;
  bool _loading = true;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/plans');
      setState(() => _items = (r['items'] as List?) ?? []);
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

  Future<void> _openForm([Map<String, dynamic>? plan]) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => PlanFormSheet(plan: plan)));
    if (changed == true) _load();
  }

  Future<void> _delete(Map<String, dynamic> plan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete plan?'),
        content: Text('Delete "${plan['name']}"? This only works if the plan has never been sold.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await StaffApiClient.instance.delete('/plans/${plan['_id']}');
      _load();
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading && _items.isEmpty && _error == null) return const Center(child: CircularProgressIndicator());
    if (_error != null && _items.isEmpty) return Center(child: Text(_error!, style: TextStyle(color: c.danger)));
    final membership = _items.where((p) => (p as Map)['kind'] != 'pt').toList();
    final pt = _items.where((p) => (p as Map)['kind'] == 'pt').toList();
    final onSale = _items.where((p) => (p as Map)['active'] != false).length;
    final shown = _tab == 0 ? membership : pt;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'plans-fab',
        backgroundColor: RepwiseColors.lime,
        foregroundColor: RepwiseColors.plum,
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('New plan', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Column(
        children: [
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                children: [
                  const Text('Plans', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                  Text('$onSale on sale · prices include GST', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 16),
                  PillTabs(labels: const ['Membership', 'Personal training'], selected: _tab, onChanged: (i) => setState(() => _tab = i)),
                  const SizedBox(height: 16),
                  if (shown.isEmpty) const EmptyRow('No plans here yet.'),
                  ...shown.map((p) => _planCard((p as Map).cast<String, dynamic>())),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _planCard(Map<String, dynamic> p) {
    final c = context.colors;
    final swatch = planColorSwatches[p['color']] ?? c.accent;
    final active = p['active'] != false;
    final dur = p['kind'] == 'pt' ? '${p['sessions'] ?? 0} sessions' : (p['months'] ?? 0) > 0 ? '${p['months']} months' : '${p['days']} days';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line), boxShadow: RepwiseShadows.card(Theme.of(context).brightness)),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(width: 6, color: swatch),
            Expanded(
              child: InkWell(
                onTap: () => _openForm(p),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(child: Text(p['name']?.toString() ?? '', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: active ? c.ink : c.muted))),
                        Text(inr(((p['price'] ?? 0) as num) / 100), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
                        PopupMenuButton<String>(
                          onSelected: (v) => v == 'edit' ? _openForm(p) : _delete(p),
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                            PopupMenuItem(value: 'delete', child: Text('Delete')),
                          ],
                        ),
                      ]),
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        Chip(label: Text(dur), visualDensity: VisualDensity.compact),
                        Chip(label: Text('Joining ${inr(((p['joiningFee'] ?? 0) as num) / 100)}'), visualDensity: VisualDensity.compact),
                        Chip(label: Text('${p['maxFreezeDays'] ?? 0} freeze days'), visualDensity: VisualDensity.compact),
                      ]),
                      const SizedBox(height: 8),
                      StatusBadge(label: active ? 'On sale' : 'Off', tone: active ? BadgeTone.active : BadgeTone.none),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
