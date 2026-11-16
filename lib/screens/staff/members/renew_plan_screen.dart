import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import 'membership_actions.dart' show paymentMethodsShort;

/// Sell/renew a plan against an existing member (POST /members/:id/memberships).
class RenewPlanScreen extends StatefulWidget {
  final String memberId;
  const RenewPlanScreen({super.key, required this.memberId});
  @override
  State<RenewPlanScreen> createState() => _RenewPlanScreenState();
}

class _RenewPlanScreenState extends State<RenewPlanScreen> {
  List<dynamic> _plans = [];
  String? _planId;
  final _discountCtrl = TextEditingController(text: '0');
  final _paymentCtrl = TextEditingController();
  String _method = 'cash';
  String? _error;
  bool _loadingPlans = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadPlans();
  }

  Future<void> _loadPlans() async {
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/plans');
      if (mounted) setState(() => _plans = ((r['items'] as List?) ?? []).where((p) => (p as Map)['active'] != false).toList());
    } on ApiError catch (_) {
    } finally {
      if (mounted) setState(() => _loadingPlans = false);
    }
  }

  Future<void> _save() async {
    if (_planId == null) {
      setState(() => _error = 'Choose a plan');
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      final body = <String, dynamic>{'planId': _planId, 'discount': ((double.tryParse(_discountCtrl.text) ?? 0) * 100).round()};
      final payAmount = double.tryParse(_paymentCtrl.text) ?? 0;
      if (payAmount > 0) body['payment'] = {'amount': (payAmount * 100).round(), 'method': _method};
      await StaffApiClient.instance.post('/members/${widget.memberId}/memberships', body);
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
      appBar: AppBar(title: const Text('Sell / renew plan')),
      body: _loadingPlans
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _planId,
                    decoration: const InputDecoration(labelText: 'Plan'),
                    items: _plans.map((p) => DropdownMenuItem(value: (p as Map)['_id'].toString(), child: Text(p['name'].toString()))).toList(),
                    onChanged: (v) => setState(() => _planId = v),
                  ),
                  const SizedBox(height: 12),
                  TextField(controller: _discountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Discount (₹)')),
                  const SizedBox(height: 12),
                  TextField(controller: _paymentCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Payment collected now (₹, optional)')),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _method,
                    decoration: const InputDecoration(labelText: 'Method'),
                    items: paymentMethodsShort.map((m) => DropdownMenuItem(value: m, child: Text(m.toUpperCase()))).toList(),
                    onChanged: (v) => setState(() => _method = v ?? _method),
                  ),
                  if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: c.danger))),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _saving ? null : _save,
                    child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Confirm'),
                  ),
                ],
              ),
            ),
    );
  }
}
