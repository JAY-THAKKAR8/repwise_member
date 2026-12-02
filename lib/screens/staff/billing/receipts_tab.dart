import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import '../staff_session.dart';

/// Receipts for the selected day + a by-method / by-staff cash-reconciliation
/// breakdown (billing.ts GET /billing/payments). Day-close PDF is opened via
/// the server's own endpoint rather than reimplemented — see billing_screen's
/// "Day close PDF" action.
class ReceiptsTab extends StatefulWidget {
  const ReceiptsTab({super.key});
  @override
  State<ReceiptsTab> createState() => _ReceiptsTabState();
}

class _ReceiptsTabState extends State<ReceiptsTab> {
  DateTime _date = DateTime.now();
  String _q = '';
  List<dynamic> _items = [];
  Map<String, dynamic> _byMethod = {};
  Map<String, dynamic> _byStaff = {};
  int _total = 0;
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

  String get _dateStr => _date.toIso8601String().substring(0, 10);

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/billing/payments', query: {'from': _dateStr, 'to': _dateStr, 'q': _q});
      if (mounted) {
        setState(() {
          _items = (r['items'] as List?) ?? [];
          _byMethod = (r['byMethod'] as Map?)?.cast<String, dynamic>() ?? {};
          _byStaff = (r['byStaff'] as Map?)?.cast<String, dynamic>() ?? {};
          _total = (r['total'] as num?)?.toInt() ?? 0;
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _downloadDayClose() async {
    try {
      final bytes = await StaffApiClient.instance.getBytes('/billing/day-close/pdf', query: {'from': _dateStr, 'to': _dateStr});
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/day-close-$_dateStr.pdf');
      await file.writeAsBytes(bytes);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved to ${file.path}')));
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        ListTile(
          title: Text(formatDate(_dateStr)),
          trailing: Wrap(spacing: 4, children: [
            IconButton(icon: const Icon(Icons.picture_as_pdf_outlined), tooltip: 'Day close PDF', onPressed: _downloadDayClose),
            const Icon(Icons.calendar_today, size: 18),
          ]),
          onTap: () async {
            final picked = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime.now());
            if (picked != null) {
              setState(() => _date = picked);
              _load();
            }
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: TextField(
            decoration: const InputDecoration(hintText: 'Search member, invoice or reference…', prefixIcon: Icon(Icons.search), isDense: true),
            onChanged: (v) {
              _q = v;
              _load();
            },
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
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          GradientHeroCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  const Expanded(child: Text('MONEY IN', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 0.5))),
                                  Text(formatDate(_dateStr), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                                ]),
                                const SizedBox(height: 8),
                                Text(inr(_total / 100), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
                                const SizedBox(height: 10),
                                Row(children: _byMethod.entries.map((e) => Padding(
                                      padding: const EdgeInsets.only(right: 20),
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text(e.key, style: const TextStyle(color: Colors.white60, fontSize: 12)),
                                        Text(inr((e.value as num) / 100), style: const TextStyle(fontWeight: FontWeight.w800)),
                                      ]),
                                    )).toList()),
                              ],
                            ),
                          ),
                          if (_byStaff.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            Text('By staff', style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 8),
                            Wrap(spacing: 8, children: _byStaff.entries.map((e) => Chip(label: Text('${e.key}: ${inr((e.value as num) / 100)}'))).toList()),
                          ],
                          const SizedBox(height: 16),
                          if (_items.isEmpty) const EmptyRow('No receipts on this day.'),
                          ..._items.map((p) {
                            final m = (p as Map).cast<String, dynamic>();
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                              child: ListTile(
                                leading: InitialsAvatar(name: m['memberName']?.toString() ?? ''),
                                title: Text(m['memberName']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text('${m['invoiceNumber'] ?? ''} · ${m['method']} · ${formatTime(m['at'] as String?)}'),
                                trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                                  Text(inr(((m['amount'] ?? 0) as num) / 100), style: const TextStyle(fontWeight: FontWeight.w800)),
                                  const StatusBadge(label: 'Paid', tone: BadgeTone.active),
                                ]),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
        ),
      ],
    );
  }
}
