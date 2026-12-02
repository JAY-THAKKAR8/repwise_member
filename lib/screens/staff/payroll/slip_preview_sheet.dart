import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../theme.dart';
import 'payroll_admin_repository.dart';

/// A single staff member's salary slip for the selected period: attendance
/// breakdown, generate (with optional allowance/advance deduction), record a
/// payment, email it. Mirrors web's PreviewSheet.
class SlipPreviewSheet extends StatefulWidget {
  final String userId;
  final String userName;
  final String period;
  const SlipPreviewSheet({super.key, required this.userId, required this.userName, required this.period});

  @override
  State<SlipPreviewSheet> createState() => _SlipPreviewSheetState();
}

class _SlipPreviewSheetState extends State<SlipPreviewSheet> {
  final _repo = const PayrollAdminRepository();
  final _allowanceCtrl = TextEditingController(text: '0');
  final _payAmountCtrl = TextEditingController();
  Map<String, dynamic>? _slip;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final slip = await _repo.fetchSlip(widget.userId, widget.period);
      if (!mounted) return;
      setState(() {
        _slip = slip;
        _allowanceCtrl.text = (slip['allowance'] ?? 0).toString();
      });
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _generate() async {
    setState(() => _busy = true);
    try {
      await _repo.generate(widget.userId, period: widget.period, allowance: num.tryParse(_allowanceCtrl.text) ?? 0);
      await _load();
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pay() async {
    final amount = num.tryParse(_payAmountCtrl.text) ?? 0;
    if (amount <= 0) return;
    setState(() => _busy = true);
    try {
      await _repo.pay(widget.userId, period: widget.period, amount: amount * 100);
      _payAmountCtrl.clear();
      await _load();
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _email() async {
    setState(() => _busy = true);
    try {
      await _repo.email(widget.userId, widget.period);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Emailed')));
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = _slip ?? {};
    final generated = (s['status'] ?? 'not_generated') != 'not_generated';
    final remaining = ((s['netPayable'] ?? 0) as num) - ((s['paidAmount'] ?? 0) as num);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(left: 16, right: 16, top: 16, bottom: MediaQuery.of(context).viewInsets.bottom + 16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.userName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Text(formatDate('${widget.period}-01'), style: TextStyle(color: c.muted)),
              const SizedBox(height: 16),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_error != null)
                Text(_error!, style: TextStyle(color: c.danger))
              else ...[
                Row(children: [
                  Expanded(child: _line(c, 'Base salary', inr(((s['baseSalary'] ?? 0) as num) / 100))),
                  Expanded(child: _line(c, 'Net payable', inr(((s['netPayable'] ?? 0) as num) / 100))),
                ]),
                if (((s['commission'] ?? 0) as num) > 0) ...[
                  const SizedBox(height: 8),
                  _line(
                    c,
                    'PT commission',
                    '+${inr(((s['commission'] ?? 0) as num) / 100)}  ·  ${s['commissionSessions'] ?? 0} session${(s['commissionSessions'] ?? 0) == 1 ? '' : 's'}',
                    valueColor: c.ok,
                  ),
                ],
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: _line(c, 'Present', '${s['presentDays'] ?? 0}/${s['workingDays'] ?? 0}')),
                  Expanded(child: _line(c, 'Absent', '${s['absentDays'] ?? 0}')),
                  Expanded(child: _line(c, 'Leave', '${s['leaveDays'] ?? 0}')),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: _line(c, 'Deduction', '−${inr(((s['deduction'] ?? 0) as num) / 100)}')),
                  Expanded(child: _line(c, 'Advance recovered', '−${inr(((s['advanceDeduction'] ?? 0) as num) / 100)}')),
                ]),
                const Divider(height: 24),
                if (!generated) ...[
                  TextField(controller: _allowanceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Allowance / bonus (₹)')),
                  const SizedBox(height: 10),
                  ElevatedButton(onPressed: _busy ? null : _generate, child: const Text('Generate slip')),
                ] else ...[
                  Row(children: [
                    Text('Status: ', style: TextStyle(color: c.muted)),
                    Text((s['status'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ]),
                  if (remaining > 0) ...[
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: TextField(controller: _payAmountCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Pay amount (of ${inr(remaining / 100)} left)'))),
                      const SizedBox(width: 10),
                      ElevatedButton(onPressed: _busy ? null : _pay, child: const Text('Pay')),
                    ]),
                  ],
                  const SizedBox(height: 10),
                  OutlinedButton.icon(onPressed: _busy ? null : _email, icon: const Icon(Icons.email_outlined, size: 18), label: const Text('Email slip')),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(RepwiseColorSet c, String label, String value, {Color? valueColor}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: c.muted, fontSize: 12)),
        Text(value, style: TextStyle(fontWeight: FontWeight.w700, color: valueColor)),
      ],
    );
  }
}
