import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'add_expense_sheet.dart';

const expenseCategories = ['rent', 'salary', 'utilities', 'equipment', 'marketing', 'maintenance', 'supplies', 'other'];
const _monthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const _pageSize = 20;

/// Expenses — mirrors the mockup: month picker, a dark "TOTAL SPENT" hero
/// (with a vs-collected/net line when the server's insights endpoint is
/// reachable), category spend bars, and an infinite-scroll "Recent" list with
/// icon chips. Backed by expenses.ts (list/add/void, never hard-deleted).
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});
  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final _scroll = ScrollController();
  List<dynamic> _items = [];
  int _total = 0;
  int _count = 0;
  Map<String, dynamic> _byCategory = {};
  int? _collected;
  DateTime _month = DateTime.now();
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;

  bool get _hasMore => _items.length < _count;

  String get _from => '${_month.year}-${_month.month.toString().padLeft(2, '0')}-01';
  String get _to {
    final lastDay = DateTime(_month.year, _month.month + 1, 0).day;
    return '${_month.year}-${_month.month.toString().padLeft(2, '0')}-${lastDay.toString().padLeft(2, '0')}';
  }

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
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/expenses', query: {'from': _from, 'to': _to, 'page': 1, 'limit': _pageSize});
      setState(() {
        _items = (r['items'] as List?) ?? [];
        _count = (r['count'] as num?)?.toInt() ?? _items.length;
        _total = (r['total'] as num?)?.toInt() ?? 0;
        _byCategory = (r['byCategory'] as Map?)?.cast<String, dynamic>() ?? {};
      });
      try {
        final d = await StaffApiClient.instance.get<Map<String, dynamic>>('/insights/dashboard');
        if (d['finance'] == true) setState(() => _collected = (((d['collected'] as Map?)?['month'] ?? 0) as num).toInt());
      } on ApiError catch (_) {}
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
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/expenses', query: {'from': _from, 'to': _to, 'page': nextPage, 'limit': _pageSize});
      if (mounted) setState(() => _items = [..._items, ...((r['items'] as List?) ?? [])]);
    } on ApiError catch (_) {
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _void(Map<String, dynamic> expense) async {
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Void expense'),
        content: TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, reasonCtrl.text.trim()), child: const Text('Void')),
        ],
      ),
    );
    if (reason == null || reason.length < 3) return;
    try {
      await StaffApiClient.instance.post('/expenses/${expense['_id']}/void', {'reason': reason});
      _load();
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _pickMonth() async {
    final now = DateTime.now();
    final options = List.generate(6, (i) => DateTime(now.year, now.month - i));
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: options.map((m) => ListTile(title: Text('${_monthNames[m.month - 1]} ${m.year}'), onTap: () => Navigator.pop(context, m))).toList(),
        ),
      ),
    );
    if (picked != null) {
      setState(() => _month = picked);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading && _items.isEmpty && _error == null) return const Center(child: CircularProgressIndicator());
    if (_error != null && _items.isEmpty) return Center(child: Text(_error!, style: TextStyle(color: c.danger)));
    final topCategories = _byCategory.entries.toList()..sort((a, b) => (b.value as num).compareTo(a.value as num));
    final maxCat = topCategories.isEmpty ? 1 : (topCategories.first.value as num);
    final net = _collected != null ? _collected! - _total : null;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'expenses-fab',
        backgroundColor: RepwiseColors.lime,
        foregroundColor: RepwiseColors.plum,
        onPressed: () async {
          final added = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const AddExpenseSheet()));
          if (added == true) _load();
        },
        icon: const Icon(Icons.add),
        label: const Text('Add expense', style: TextStyle(fontWeight: FontWeight.w800)),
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
                  Row(
                    children: [
                      const Expanded(child: Text('Expenses', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900))),
                      OutlinedButton.icon(onPressed: _pickMonth, icon: const Icon(Icons.expand_more, size: 18), label: Text(_monthNames[_month.month - 1])),
                    ],
                  ),
                  const SizedBox(height: 16),
                  GradientHeroCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('TOTAL SPENT · ${_monthNames[_month.month - 1].toUpperCase()}', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 0.5)),
                        const SizedBox(height: 8),
                        Text(inr(_total / 100), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
                        if (_collected != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text('vs ${inr(_collected! / 100)} collected · net ${inr((net ?? 0) / 100)}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (topCategories.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                      child: Column(
                        children: topCategories.map((e) {
                          final frac = (e.value as num) / maxCat;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Expanded(child: Text(_cap(e.key), style: const TextStyle(fontWeight: FontWeight.w700))),
                                  Text(inr((e.value as num) / 100), style: const TextStyle(fontWeight: FontWeight.w700)),
                                ]),
                                const SizedBox(height: 6),
                                ClipRRect(borderRadius: BorderRadius.circular(999), child: LinearProgressIndicator(value: frac.toDouble(), minHeight: 8, backgroundColor: c.surface2, valueColor: AlwaysStoppedAnimation(c.accent))),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  const SizedBox(height: 20),
                  Row(children: [
                    const Expanded(child: Text('Recent', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                    Text('${_items.length} of $_count', style: TextStyle(color: c.muted)),
                  ]),
                  const SizedBox(height: 8),
                  if (_items.isEmpty) const EmptyRow('No expenses this month.'),
                  ..._items.map((e) {
                    final m = (e as Map).cast<String, dynamic>();
                    final voided = m['voided'] == true;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                      child: ListTile(
                        leading: Container(width: 40, height: 40, decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(RepwiseRadius.sm)), child: Icon(Icons.account_balance_wallet_outlined, color: c.accent, size: 18)),
                        title: Text((m['description'] ?? '').toString().isEmpty ? _cap(m['category']?.toString() ?? '') : m['description'].toString(), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, decoration: voided ? TextDecoration.lineThrough : null)),
                        subtitle: Text('${_cap(m['category']?.toString() ?? '')} · ${m['vendor'] ?? ''} · ${formatDate(m['date'] as String?)}', style: const TextStyle(fontSize: 13)),
                        trailing: Text(inr(((m['amount'] ?? 0) as num) / 100), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: voided ? c.muted : c.ink)),
                        onLongPress: voided ? null : () => _void(m),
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

  String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
