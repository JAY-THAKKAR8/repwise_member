import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../staff_session.dart';
import 'record_payment_screen.dart';

const _pageSize = 20;

/// Members with an outstanding balance (billing.ts GET /billing/dues) — infinite-scroll paginated.
class DuesTab extends StatefulWidget {
  const DuesTab({super.key});
  @override
  State<DuesTab> createState() => _DuesTabState();
}

class _DuesTabState extends State<DuesTab> {
  final _scroll = ScrollController();
  List<dynamic> _items = [];
  int _totalDue = 0;
  int _count = 0;
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;

  bool get _hasMore => _items.length < _count;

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
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/billing/dues', query: {'page': 1, 'limit': _pageSize});
      if (mounted) {
        setState(() {
          _items = (r['items'] as List?) ?? [];
          _totalDue = (r['total'] as num?)?.toInt() ?? 0;
          _count = (r['count'] as num?)?.toInt() ?? _items.length;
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
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/billing/dues', query: {'page': nextPage, 'limit': _pageSize});
      if (mounted) setState(() => _items = [..._items, ...((r['items'] as List?) ?? [])]);
    } on ApiError catch (_) {
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading && _items.isEmpty && _error == null) return const Center(child: CircularProgressIndicator());
    if (_error != null && _items.isEmpty) return Center(child: Text(_error!, style: TextStyle(color: c.danger)));
    return Column(
      children: [
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        controller: _scroll,
        itemCount: _items.length + 1 + (_hasMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _items.isEmpty ? 'No outstanding dues.' : '${inr(_totalDue / 100)} outstanding across $_count member${_count == 1 ? '' : 's'}',
                style: TextStyle(color: c.muted, fontSize: 14),
              ),
            );
          }
          final idx = i - 1;
          if (idx >= _items.length) {
            return const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
          }
          final m = (_items[idx] as Map).cast<String, dynamic>();
          return ListTile(
            title: Text((m['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            subtitle: Text(phoneIN((m['phone'] ?? '').toString()), style: const TextStyle(fontSize: 13)),
            trailing: Text(inr(((m['due'] ?? 0) as num) / 100), style: TextStyle(color: c.danger, fontWeight: FontWeight.w700, fontSize: 15)),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => RecordPaymentScreen(memberId: (m['_id'] ?? '').toString(), memberName: (m['name'] ?? '').toString())),
            ).then((changed) {
              if (changed == true) _load();
            }),
          );
        },
      ),
          ),
        ),
      ],
    );
  }
}
