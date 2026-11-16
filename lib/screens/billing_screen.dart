import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../api_client.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';

class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});
  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  List<dynamic>? _plans;
  List<dynamic>? _invoices;
  String? _error;
  String? _downloadingId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final plansRes = await ApiClient.instance.get<Map<String, dynamic>>('/plans');
      final invRes = await ApiClient.instance.get<Map<String, dynamic>>('/invoices');
      if (!mounted) return;
      setState(() {
        _plans = plansRes['plans'] ?? [];
        _invoices = invRes['invoices'] ?? [];
        _error = null;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  Future<void> _downloadInvoice(String id, String number) async {
    setState(() => _downloadingId = id);
    try {
      final bytes = await ApiClient.instance.getBytes('/invoices/$id/pdf');
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/invoice-$number.pdf');
      await file.writeAsBytes(bytes);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved to ${file.path}')));
    } on ApiError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _downloadingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PortalScaffold(
      title: 'Billing',
      subtitle: 'Your plans and invoices.',
      onRefresh: _load,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_error != null) ErrorBanner(_error!),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PanelHeader(title: 'Plan history'),
                if (_plans == null)
                  const CenteredSpinner()
                else if (_plans!.isEmpty)
                  const EmptyRow('No plans yet.')
                else
                  Column(
                    children: _plans!.map<Widget>((p) {
                      final plan = p['plan'] as Map<String, dynamic>? ?? {};
                      final price = ((p['price'] ?? 0) as num) - ((p['discount'] ?? 0) as num);
                      return ListTile(
                        title: Text(plan['name'] ?? 'Plan', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                        subtitle: Text('${formatDate(p['start'])} – ${formatDate(p['end'])}', style: const TextStyle(fontSize: 12.5, color: RepwiseColors.muted)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(inr(price), style: const TextStyle(fontSize: 13)),
                            const SizedBox(width: 8),
                            StatusBadge.fromStatus(p['status'] ?? ''),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PanelHeader(title: 'Invoices'),
                if (_invoices == null)
                  const CenteredSpinner()
                else if (_invoices!.isEmpty)
                  const EmptyRow('No invoices yet.')
                else
                  Column(
                    children: _invoices!.map<Widget>((inv) {
                      final due = (inv['due'] ?? 0) as num;
                      final id = inv['id'] as String;
                      return ListTile(
                        leading: const Icon(Icons.description_outlined, color: RepwiseColors.muted),
                        title: Text(inv['number'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                        subtitle: Text(formatDate(inv['date']), style: const TextStyle(fontSize: 12.5, color: RepwiseColors.muted)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(inr(inv['total'] ?? 0), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                                if (due > 0) Text('${inr(due)} due', style: const TextStyle(fontSize: 11.5, color: RepwiseColors.danger)),
                              ],
                            ),
                            const SizedBox(width: 6),
                            _downloadingId == id
                                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                : IconButton(
                                    icon: const Icon(Icons.download_outlined, size: 20),
                                    onPressed: () => _downloadInvoice(id, inv['number']),
                                  ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
