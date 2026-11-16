import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';

const billingMethods = ['cash', 'card', 'upi', 'bank'];

/// Picks one of the member's open invoices and records a payment against it
/// (POST /billing/invoices/:id/payments).
class RecordPaymentScreen extends StatefulWidget {
  final String memberId;
  final String memberName;
  const RecordPaymentScreen({super.key, required this.memberId, required this.memberName});
  @override
  State<RecordPaymentScreen> createState() => _RecordPaymentScreenState();
}

class _RecordPaymentScreenState extends State<RecordPaymentScreen> {
  List<dynamic> _invoices = [];
  Map<String, dynamic>? _selected;
  final _amountCtrl = TextEditingController();
  String _method = 'cash';
  String? _error;
  bool _loading = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/billing/invoices', query: {'q': widget.memberName, 'status': 'open'});
      if (mounted) setState(() => _invoices = (r['items'] as List?) ?? []);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    final invoice = _selected;
    final amount = double.tryParse(_amountCtrl.text.trim());
    if (invoice == null || amount == null || amount <= 0) return;
    setState(() => _submitting = true);
    try {
      await StaffApiClient.instance.post('/billing/invoices/${invoice['_id']}/payments', {'amount': (amount * 100).round(), 'method': _method});
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(title: Text('Record payment — ${widget.memberName}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_invoices.isEmpty) Text('No open invoice found for this member.', style: TextStyle(color: c.muted)),
                  ..._invoices.map((e) {
                    final inv = (e as Map).cast<String, dynamic>();
                    final selected = _selected?['_id'] == inv['_id'];
                    return Card(
                      color: selected ? c.accentSoft : null,
                      child: ListTile(
                        title: Text((inv['number'] ?? '').toString()),
                        subtitle: Text('Balance: ${inr(((inv['balance'] ?? inv['total'] ?? 0) as num) / 100)}'),
                        onTap: () => setState(() => _selected = inv),
                      ),
                    );
                  }),
                  const SizedBox(height: 16),
                  TextField(controller: _amountCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Amount (₹)')),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _method,
                    decoration: const InputDecoration(labelText: 'Method'),
                    items: billingMethods.map((m) => DropdownMenuItem(value: m, child: Text(m.toUpperCase()))).toList(),
                    onChanged: (v) => setState(() => _method = v ?? 'cash'),
                  ),
                  if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: c.danger))),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: (_selected != null && !_submitting) ? _submit : null,
                    child: _submitting ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Record payment'),
                  ),
                ],
              ),
            ),
    );
  }
}
