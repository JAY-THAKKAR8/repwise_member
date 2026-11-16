import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../plans/plans_screen.dart' show planColorSwatches;

const paymentMethods = ['cash', 'upi', 'card', 'bank'];

/// New member admission — a 3-step wizard (profile → plan → payment) matching
/// the mockup's step-circle header and color-striped plan cards. One POST
/// /members call at the end carries the whole thing (profile + optional plan
/// sale + payment) in one transaction; the PIN is shown once on success.
class AdmissionScreen extends StatefulWidget {
  /// When opened from a lead's "Mark joined" action, passing this links the
  /// lead to the new member — members.ts flips the lead to stage 'won' itself.
  final String? leadId;
  final String? prefillName;
  final String? prefillPhone;
  const AdmissionScreen({super.key, this.leadId, this.prefillName, this.prefillPhone});
  @override
  State<AdmissionScreen> createState() => _AdmissionScreenState();
}

class _AdmissionScreenState extends State<AdmissionScreen> {
  int _step = 0;
  late final _nameCtrl = TextEditingController(text: widget.prefillName ?? '');
  late final _phoneCtrl = TextEditingController(text: widget.prefillPhone ?? '');
  final _emailCtrl = TextEditingController();
  final _discountCtrl = TextEditingController(text: '0');
  final _paymentCtrl = TextEditingController();
  List<dynamic> _plans = [];
  String? _planId;
  String _method = 'cash';
  bool _consent = false;
  bool _whatsapp = false;
  String? _error;
  bool _saving = false;
  bool _loadingPlans = true;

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

  Map<String, dynamic>? get _selectedPlan => _plans.cast<Map<String, dynamic>?>().firstWhere((p) => p?['_id'] == _planId, orElse: () => null);

  int get _discountPaise => ((double.tryParse(_discountCtrl.text) ?? 0) * 100).round();
  int get _planTotal {
    final plan = _selectedPlan;
    if (plan == null) return 0;
    final price = (plan['price'] as num?)?.toInt() ?? 0;
    final joining = (plan['joiningFee'] as num?)?.toInt() ?? 0;
    return (price + joining - _discountPaise).clamp(0, 1 << 30);
  }

  bool get _step1Valid => _nameCtrl.text.trim().isNotEmpty && _phoneCtrl.text.trim().length == 10 && _consent;

  Future<void> _finish() async {
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      final body = <String, dynamic>{
        'name': _nameCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'email': _emailCtrl.text.trim(),
        'consent': {'given': true, 'whatsapp': _whatsapp},
        if (widget.leadId != null) 'leadId': widget.leadId,
      };
      if (_planId != null) {
        body['planId'] = _planId;
        body['discount'] = _discountPaise;
        final payAmount = double.tryParse(_paymentCtrl.text) ?? 0;
        if (payAmount > 0) body['payment'] = {'amount': (payAmount * 100).round(), 'method': _method};
      }
      final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/members', body);
      final member = (r['member'] as Map).cast<String, dynamic>();
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Member admitted'),
            content: Text('${member['name']} — code ${member['code']}\nPIN: ${member['pin']}\n\nShare this PIN with the member for check-in.'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
          ),
        );
        if (mounted) Navigator.of(context).pop(true);
      }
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
      backgroundColor: c.bg,
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).pop(false)),
        title: const Text('New admission'),
        actions: [Padding(padding: const EdgeInsets.only(right: 16), child: Center(child: Text('Step ${_step + 1} of 3', style: TextStyle(color: c.muted))))],
      ),
      body: Column(
        children: [
          _stepHeader(c),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: switch (_step) {
                0 => _profileStep(c),
                1 => _planStep(c),
                _ => _paymentStep(c),
              },
            ),
          ),
          _bottomBar(c),
        ],
      ),
    );
  }

  Widget _stepHeader(RepwiseColorSet c) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: List.generate(5, (i) {
          if (i.isOdd) {
            final stepIndex = (i - 1) ~/ 2;
            final filled = stepIndex < _step;
            return Expanded(child: Container(height: 3, color: filled ? c.accent : c.line));
          }
          final stepIndex = i ~/ 2;
          final done = stepIndex < _step;
          final active = stepIndex == _step;
          final circle = CircleAvatar(
            radius: 14,
            backgroundColor: done ? RepwiseColors.lime : (active ? c.accent : c.surface2),
            child: done ? const Icon(Icons.check, size: 16, color: RepwiseColors.plum) : Text('${stepIndex + 1}', style: TextStyle(color: active ? Colors.white : c.muted, fontWeight: FontWeight.w700)),
          );
          // Only completed steps are tappable to jump back — the step ahead
          // still needs its own validation (name/phone/consent, a plan, etc).
          return done ? InkWell(borderRadius: BorderRadius.circular(14), onTap: () => setState(() => _step = stepIndex), child: circle) : circle;
        }),
      ),
    );
  }

  Widget _profileStep(RepwiseColorSet c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Member details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.ink)),
        const SizedBox(height: 16),
        TextField(controller: _nameCtrl, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Full name')),
        const SizedBox(height: 12),
        TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, maxLength: 10, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Mobile number', counterText: '')),
        const SizedBox(height: 12),
        TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Email (optional)')),
        const SizedBox(height: 16),
        CheckboxListTile(contentPadding: EdgeInsets.zero, title: const Text('Member consents to their data being stored'), value: _consent, onChanged: (v) => setState(() => _consent = v ?? false)),
        CheckboxListTile(contentPadding: EdgeInsets.zero, title: const Text('Opt in to WhatsApp messages'), value: _whatsapp, onChanged: (v) => setState(() => _whatsapp = v ?? false)),
      ],
    );
  }

  Widget _planStep(RepwiseColorSet c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
          child: Row(children: [
            CircleAvatar(backgroundColor: c.accentSoft, child: Text(_nameCtrl.text.isNotEmpty ? _nameCtrl.text.trim()[0].toUpperCase() : '?', style: TextStyle(color: c.accent, fontWeight: FontWeight.w700))),
            const SizedBox(width: 12),
            Expanded(child: Text(_nameCtrl.text.trim(), style: const TextStyle(fontWeight: FontWeight.w700))),
            TextButton(onPressed: () => setState(() => _step = 0), child: const Text('Edit')),
          ]),
        ),
        const SizedBox(height: 16),
        Text('Choose a plan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.ink)),
        Text('Or save details now and sell a plan later.', style: TextStyle(color: c.muted)),
        const SizedBox(height: 12),
        if (_loadingPlans)
          const Center(child: CircularProgressIndicator())
        else if (_plans.isEmpty)
          Text('No plans set up yet — add one from Plans first, or save this member without a plan.', style: TextStyle(color: c.muted))
        else
          ..._plans.map((p) {
            final plan = (p as Map).cast<String, dynamic>();
            final selected = _planId == plan['_id'];
            final stripe = planColorSwatches[plan['color']] ?? c.accent;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(RepwiseRadius.md),
                border: Border.all(color: selected ? c.accent : c.line, width: selected ? 2 : 1),
              ),
              child: RadioListTile<String>(
                value: plan['_id'].toString(),
                groupValue: _planId,
                onChanged: (v) => setState(() => _planId = v),
                secondary: Container(width: 4, height: 40, color: stripe),
                title: Text(plan['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(plan['kind'] == 'pt' ? '${plan['sessions']} sessions' : (plan['months'] ?? 0) > 0 ? '${plan['months']} months' : '${plan['days']} days'),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            );
          }),
        if (_planId != null) ...[
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(decoration: const InputDecoration(labelText: 'Discount (₹)'), controller: _discountCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}))),
          ]),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _priceRow(c, _selectedPlan?['name']?.toString() ?? '', inr(((_selectedPlan?['price'] ?? 0) as num) / 100)),
                _priceRow(c, 'Joining fee', inr(((_selectedPlan?['joiningFee'] ?? 0) as num) / 100)),
                if (_discountPaise > 0) _priceRow(c, 'Discount', '− ${inr(_discountPaise / 100)}', color: c.ok),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _priceRow(RepwiseColorSet c, String label, String value, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label, style: TextStyle(color: c.ink2)), Text(value, style: TextStyle(fontWeight: FontWeight.w700, color: color))]),
      );

  Widget _paymentStep(RepwiseColorSet c) {
    if (_planId == null) {
      return Text('No plan was selected — the member will be saved without a payment to collect.', style: TextStyle(color: c.muted));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Collect payment', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.ink)),
        Text('Optional — you can also collect this later from Billing.', style: TextStyle(color: c.muted)),
        const SizedBox(height: 16),
        TextField(controller: _paymentCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Amount (₹)', hintText: inr(_planTotal / 100))),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _method,
          decoration: const InputDecoration(labelText: 'Method'),
          items: paymentMethods.map((m) => DropdownMenuItem(value: m, child: Text(m.toUpperCase()))).toList(),
          onChanged: (v) => setState(() => _method = v ?? _method),
        ),
      ],
    );
  }

  Widget _bottomBar(RepwiseColorSet c) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.line))),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (_step == 1 && _planId != null) ...[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Total', style: TextStyle(color: c.muted, fontSize: 12)),
                  Text(inr(_planTotal / 100), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                ],
              ),
              const SizedBox(width: 16),
            ],
            if (_error != null) Expanded(child: Text(_error!, style: TextStyle(color: c.danger))) else const Spacer(),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: _saving
                  ? null
                  : () {
                      if (_step == 0) {
                        if (!_step1Valid) {
                          setState(() => _error = 'Enter a name and 10-digit phone, and confirm consent.');
                          return;
                        }
                        setState(() {
                          _error = null;
                          _step = 1;
                        });
                      } else if (_step == 1) {
                        setState(() {
                          _step = 2;
                          // Prefill with the discounted total — still a plain editable field,
                          // so the desk can collect a partial amount instead.
                          if (_paymentCtrl.text.isEmpty && _planId != null) _paymentCtrl.text = (_planTotal / 100).toStringAsFixed(_planTotal % 100 == 0 ? 0 : 2);
                        });
                      } else {
                        _finish();
                      }
                    },
              child: _saving
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(_step == 0 ? 'Next: plan →' : _step == 1 ? 'Next: payment →' : 'Finish admission'),
            ),
          ],
        ),
      ),
    );
  }
}
