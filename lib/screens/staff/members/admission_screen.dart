import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../plans/plans_screen.dart' show planColorSwatches;
import 'admission_cubit.dart';
import 'admission_repository.dart';

/// New member admission — a 3-step wizard (profile → plan → payment) matching
/// the mockup's step-circle header and color-striped plan cards. One POST
/// /members call at the end carries the whole thing (profile + optional plan
/// sale + payment) in one transaction; the PIN is shown once on success.
class AdmissionScreen extends StatelessWidget {
  /// When opened from a lead's "Mark joined" action, passing this links the
  /// lead to the new member — members.ts flips the lead to stage 'won' itself.
  final String? leadId;
  final String? prefillName;
  final String? prefillPhone;
  final AdmissionRepository repository;
  const AdmissionScreen({super.key, this.leadId, this.prefillName, this.prefillPhone, this.repository = const AdmissionRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AdmissionCubit(repository, prefillName: prefillName, prefillPhone: prefillPhone, leadId: leadId)..loadPlans(),
      child: const _AdmissionView(),
    );
  }
}

class _AdmissionView extends StatefulWidget {
  const _AdmissionView();
  @override
  State<_AdmissionView> createState() => _AdmissionViewState();
}

// Only manages TextEditingController lifecycle — never calls setState; all
// real state lives in AdmissionCubit.
class _AdmissionViewState extends State<_AdmissionView> {
  late final _nameCtrl = TextEditingController(text: context.read<AdmissionCubit>().state.name);
  late final _phoneCtrl = TextEditingController(text: context.read<AdmissionCubit>().state.phone);
  final _emailCtrl = TextEditingController();
  final _discountCtrl = TextEditingController(text: '0');
  final _paymentCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _discountCtrl.dispose();
    _paymentCtrl.dispose();
    super.dispose();
  }

  Future<void> _finish(BuildContext context) async {
    final cubit = context.read<AdmissionCubit>();
    final member = await cubit.finish();
    if (member == null || !mounted) return;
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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<AdmissionCubit, AdmissionState>(
      builder: (context, state) {
        final cubit = context.read<AdmissionCubit>();
        return Scaffold(
          backgroundColor: c.bg,
          appBar: AppBar(
            leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).pop(false)),
            title: const Text('New admission'),
            actions: [Padding(padding: const EdgeInsets.only(right: 16), child: Center(child: Text('Step ${state.step + 1} of 3', style: TextStyle(color: c.muted))))],
          ),
          body: Column(
            children: [
              _stepHeader(c, state, cubit),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: switch (state.step) {
                    0 => _profileStep(c, state, cubit),
                    1 => _planStep(c, state, cubit),
                    _ => _paymentStep(c, state, cubit),
                  },
                ),
              ),
              _bottomBar(context, c, state, cubit),
            ],
          ),
        );
      },
    );
  }

  Widget _stepHeader(RepwiseColorSet c, AdmissionState state, AdmissionCubit cubit) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: List.generate(5, (i) {
          if (i.isOdd) {
            final stepIndex = (i - 1) ~/ 2;
            final filled = stepIndex < state.step;
            return Expanded(child: Container(height: 3, color: filled ? c.accent : c.line));
          }
          final stepIndex = i ~/ 2;
          final done = stepIndex < state.step;
          final active = stepIndex == state.step;
          final circle = CircleAvatar(
            radius: 14,
            backgroundColor: done ? RepwiseColors.lime : (active ? c.accent : c.surface2),
            child: done ? const Icon(Icons.check, size: 16, color: RepwiseColors.plum) : Text('${stepIndex + 1}', style: TextStyle(color: active ? Colors.white : c.muted, fontWeight: FontWeight.w700)),
          );
          // Only completed steps are tappable to jump back — the step ahead
          // still needs its own validation (name/phone/consent, a plan, etc).
          return done ? InkWell(borderRadius: BorderRadius.circular(14), onTap: () => cubit.goToStep(stepIndex), child: circle) : circle;
        }),
      ),
    );
  }

  Widget _profileStep(RepwiseColorSet c, AdmissionState state, AdmissionCubit cubit) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Member details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.ink)),
        const SizedBox(height: 16),
        TextField(controller: _nameCtrl, onChanged: cubit.setName, decoration: const InputDecoration(labelText: 'Full name')),
        const SizedBox(height: 12),
        TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, maxLength: 10, onChanged: cubit.setPhone, decoration: const InputDecoration(labelText: 'Mobile number', counterText: '')),
        const SizedBox(height: 12),
        TextField(controller: _emailCtrl, onChanged: cubit.setEmail, decoration: const InputDecoration(labelText: 'Email (optional)')),
        const SizedBox(height: 16),
        CheckboxListTile(contentPadding: EdgeInsets.zero, title: const Text('Member consents to their data being stored'), value: state.consent, onChanged: (v) => cubit.setConsent(v ?? false)),
        CheckboxListTile(contentPadding: EdgeInsets.zero, title: const Text('Opt in to WhatsApp messages'), value: state.whatsapp, onChanged: (v) => cubit.setWhatsapp(v ?? false)),
      ],
    );
  }

  Widget _planStep(RepwiseColorSet c, AdmissionState state, AdmissionCubit cubit) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
          child: Row(children: [
            CircleAvatar(backgroundColor: c.accentSoft, child: Text(state.name.isNotEmpty ? state.name.trim()[0].toUpperCase() : '?', style: TextStyle(color: c.accent, fontWeight: FontWeight.w700))),
            const SizedBox(width: 12),
            Expanded(child: Text(state.name.trim(), style: const TextStyle(fontWeight: FontWeight.w700))),
            TextButton(onPressed: () => cubit.goToStep(0), child: const Text('Edit')),
          ]),
        ),
        const SizedBox(height: 16),
        Text('Choose a plan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.ink)),
        Text('Or save details now and sell a plan later.', style: TextStyle(color: c.muted)),
        const SizedBox(height: 12),
        if (state.loadingPlans)
          const Center(child: CircularProgressIndicator())
        else if (state.plans.isEmpty)
          Text('No plans set up yet — add one from Plans first, or save this member without a plan.', style: TextStyle(color: c.muted))
        else
          ...state.plans.map((p) {
            final plan = (p as Map).cast<String, dynamic>();
            final selected = state.planId == plan['_id'];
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
                groupValue: state.planId,
                onChanged: cubit.setPlanId,
                secondary: Container(width: 4, height: 40, color: stripe),
                title: Text(plan['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(plan['kind'] == 'pt' ? '${plan['sessions']} sessions' : (plan['months'] ?? 0) > 0 ? '${plan['months']} months' : '${plan['days']} days'),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            );
          }),
        if (state.planId != null) ...[
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(decoration: const InputDecoration(labelText: 'Discount (₹)'), controller: _discountCtrl, keyboardType: TextInputType.number, onChanged: cubit.setDiscountText)),
          ]),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _priceRow(c, state.selectedPlan?['name']?.toString() ?? '', inr(((state.selectedPlan?['price'] ?? 0) as num) / 100)),
                _priceRow(c, 'Joining fee', inr(((state.selectedPlan?['joiningFee'] ?? 0) as num) / 100)),
                if (state.discountPaise > 0) _priceRow(c, 'Discount', '− ${inr(state.discountPaise / 100)}', color: c.ok),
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

  Widget _paymentStep(RepwiseColorSet c, AdmissionState state, AdmissionCubit cubit) {
    if (state.planId == null) {
      return Text('No plan was selected — the member will be saved without a payment to collect.', style: TextStyle(color: c.muted));
    }
    if (_paymentCtrl.text != state.paymentText) _paymentCtrl.text = state.paymentText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Collect payment', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.ink)),
        Text('Optional — you can also collect this later from Billing.', style: TextStyle(color: c.muted)),
        const SizedBox(height: 16),
        TextField(controller: _paymentCtrl, keyboardType: TextInputType.number, onChanged: cubit.setPaymentText, decoration: InputDecoration(labelText: 'Amount (₹)', hintText: inr(state.planTotal / 100))),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: state.method,
          decoration: const InputDecoration(labelText: 'Method'),
          items: paymentMethods.map((m) => DropdownMenuItem(value: m, child: Text(m.toUpperCase()))).toList(),
          onChanged: (v) => cubit.setMethod(v ?? state.method),
        ),
      ],
    );
  }

  Widget _bottomBar(BuildContext context, RepwiseColorSet c, AdmissionState state, AdmissionCubit cubit) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.line))),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (state.step == 1 && state.planId != null) ...[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Total', style: TextStyle(color: c.muted, fontSize: 12)),
                  Text(inr(state.planTotal / 100), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                ],
              ),
              const SizedBox(width: 16),
            ],
            if (state.error != null) Expanded(child: Text(state.error!, style: TextStyle(color: c.danger))) else const Spacer(),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: state.saving
                  ? null
                  : () {
                      if (state.step == 0) {
                        cubit.goToPlanStep();
                      } else if (state.step == 1) {
                        cubit.goToPaymentStep();
                      } else {
                        _finish(context);
                      }
                    },
              child: state.saving
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(state.step == 0 ? 'Next: plan →' : state.step == 1 ? 'Next: payment →' : 'Finish admission'),
            ),
          ],
        ),
      ),
    );
  }
}
