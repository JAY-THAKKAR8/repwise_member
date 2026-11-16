import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import '../staff_session.dart';
import 'invoice_detail_screen.dart';
import 'new_invoice_screen.dart';

const invoiceStatusTabs = ['all', 'unpaid', 'partial', 'paid', 'void'];
const _pageSize = 20;
String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Invoice ledger with status filter + GST identity (billing.ts GET /invoices).
/// Infinite-scroll paginated — the API caps a page at 100, and gyms like this
/// one can have hundreds of invoices.
class InvoicesTab extends StatefulWidget {
  const InvoicesTab({super.key});
  @override
  State<InvoicesTab> createState() => _InvoicesTabState();
}

class _InvoicesTabState extends State<InvoicesTab> {
  final _scroll = ScrollController();
  List<dynamic> _items = [];
  Map<String, dynamic> _statusCounts = {};
  int _total = 0;
  int _page = 1;
  String _status = 'all';
  String? _error;
  bool _loading = true;
  bool _loadingMore = false;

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
      _page = 1;
    });
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/billing/invoices', query: {'status': _status == 'all' ? '' : _status, 'page': 1, 'limit': _pageSize});
      if (mounted) {
        setState(() {
          _items = (r['items'] as List?) ?? [];
          _statusCounts = (r['statusCounts'] as Map?)?.cast<String, dynamic>() ?? {};
          _total = (r['total'] as num?)?.toInt() ?? _items.length;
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
      final nextPage = _page + 1;
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/billing/invoices', query: {'status': _status == 'all' ? '' : _status, 'page': nextPage, 'limit': _pageSize});
      if (mounted) {
        setState(() {
          _items = [..._items, ...((r['items'] as List?) ?? [])];
          _page = nextPage;
        });
      }
    } on ApiError catch (_) {
      // Silent — the user can keep scrolling to retry, no need for a blocking error here.
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        heroTag: 'invoices-fab',
        onPressed: () async {
          final created = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const NewInvoiceScreen()));
          if (created == true) _load();
        },
        child: const Icon(Icons.receipt_long),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: invoiceStatusTabs.map((s) {
                final count = _statusCounts[s];
                final selected = _status == s;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(count != null ? '${_cap(s)} ($count)' : _cap(s), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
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
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(child: Text(_error!, style: TextStyle(color: c.danger)))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.builder(
                          controller: _scroll,
                          itemCount: _items.isEmpty ? 1 : _items.length + (_hasMore ? 1 : 0),
                          itemBuilder: (context, i) {
                            if (_items.isEmpty) return const EmptyRow('No invoices here.');
                            if (i >= _items.length) {
                              return const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
                            }
                            final m = (_items[i] as Map).cast<String, dynamic>();
                            return ListTile(
                              title: Text(m['number']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                              subtitle: Text('${(m['memberSnapshot'] as Map?)?['name'] ?? ''} · ${formatDate(m['date'] as String?)}', style: const TextStyle(fontSize: 13)),
                              trailing: Text(inr(((m['total'] ?? 0) as num) / 100), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                              onTap: () async {
                                final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoiceId: m['_id'].toString())));
                                if (changed == true) _load();
                              },
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
