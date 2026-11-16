import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import 'record_payment_screen.dart' show billingMethods;

class _Line {
  final descCtrl = TextEditingController();
  final qtyCtrl = TextEditingController(text: '1');
  final priceCtrl = TextEditingController(text: '0');
}

/// Ad-hoc invoice (supplements, PT add-on, locker, etc) — POST /billing/invoices.
class NewInvoiceScreen extends StatefulWidget {
  const NewInvoiceScreen({super.key});
  @override
  State<NewInvoiceScreen> createState() => _NewInvoiceScreenState();
}

class _NewInvoiceScreenState extends State<NewInvoiceScreen> {
  final _searchCtrl = TextEditingController();
  List<dynamic> _results = [];
  Map<String, dynamic>? _member;
  Timer? _debounce;
  final List<_Line> _lines = [_Line()];
  final _paymentCtrl = TextEditingController();
  String _method = 'cash';
  String? _error;
  bool _saving = false;

  void _onSearchChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(q));
  }

  Future<void> _search(String q) async {
    if (q.trim().isEmpty) {
      setState(() => _results = []);
      return;
    }
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/members/search', query: {'q': q.trim()});
      if (mounted) setState(() => _results = (r['items'] as List?) ?? []);
    } on ApiError catch (_) {}
  }

  Future<void> _save() async {
    if (_member == null) {
      setState(() => _error = 'Pick a member');
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      final body = <String, dynamic>{
        'memberId': _member!['_id'],
        'lines': _lines
            .where((l) => l.descCtrl.text.trim().isNotEmpty)
            .map((l) => {
                  'description': l.descCtrl.text.trim(),
                  'qty': int.tryParse(l.qtyCtrl.text) ?? 1,
                  'unitPrice': ((double.tryParse(l.priceCtrl.text) ?? 0) * 100).round(),
                })
            .toList(),
      };
      final payAmount = double.tryParse(_paymentCtrl.text) ?? 0;
      if (payAmount > 0) body['payment'] = {'amount': (payAmount * 100).round(), 'method': _method};
      await StaffApiClient.instance.post('/billing/invoices', body);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(title: const Text('New invoice')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_member == null) ...[
              TextField(controller: _searchCtrl, onChanged: _onSearchChanged, decoration: const InputDecoration(labelText: 'Search member', prefixIcon: Icon(Icons.search))),
              ..._results.map((r) {
                final m = (r as Map).cast<String, dynamic>();
                return ListTile(title: Text(m['name']?.toString() ?? ''), subtitle: Text(m['phone']?.toString() ?? ''), onTap: () => setState(() => _member = m));
              }),
            ] else
              ListTile(
                title: Text(_member!['name']?.toString() ?? ''),
                subtitle: Text(_member!['phone']?.toString() ?? ''),
                trailing: TextButton(onPressed: () => setState(() => _member = null), child: const Text('Change')),
              ),
            const Divider(height: 24),
            Text('Line items', style: Theme.of(context).textTheme.titleMedium),
            ..._lines.map((l) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    Expanded(flex: 3, child: TextField(controller: l.descCtrl, decoration: const InputDecoration(labelText: 'Description'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: l.qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Qty'))),
                    const SizedBox(width: 8),
                    Expanded(flex: 2, child: TextField(controller: l.priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price ₹'))),
                  ]),
                )),
            TextButton(onPressed: () => setState(() => _lines.add(_Line())), child: const Text('+ Add line')),
            const Divider(height: 24),
            TextField(controller: _paymentCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Payment collected now (₹, optional)')),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _method,
              decoration: const InputDecoration(labelText: 'Method'),
              items: billingMethods.map((m) => DropdownMenuItem(value: m, child: Text(m.toUpperCase()))).toList(),
              onChanged: (v) => setState(() => _method = v ?? _method),
            ),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: c.danger))),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Create invoice'),
            ),
          ],
        ),
      ),
    );
  }
}
