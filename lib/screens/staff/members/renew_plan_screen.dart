import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../theme.dart';
import 'membership_actions.dart' show paymentMethodsShort;
import 'renew_plan_cubit.dart';
import 'renew_plan_repository.dart';

/// Sell/renew a plan against an existing member (POST /members/:id/memberships).
class RenewPlanScreen extends StatelessWidget {
  final String memberId;
  final RenewPlanRepository repository;
  const RenewPlanScreen({super.key, required this.memberId, this.repository = const RenewPlanRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => RenewPlanCubit(repository, memberId)..loadPlans(),
      child: const _RenewPlanView(),
    );
  }
}

class _RenewPlanView extends StatefulWidget {
  const _RenewPlanView();
  @override
  State<_RenewPlanView> createState() => _RenewPlanViewState();
}

// Only manages TextEditingController lifecycle — never calls setState.
class _RenewPlanViewState extends State<_RenewPlanView> {
  final _discountCtrl = TextEditingController(text: '0');
  final _paymentCtrl = TextEditingController();

  @override
  void dispose() {
    _discountCtrl.dispose();
    _paymentCtrl.dispose();
    super.dispose();
  }

  Future<void> _save(BuildContext context) async {
    final cubit = context.read<RenewPlanCubit>();
    await cubit.save(discountText: _discountCtrl.text, paymentText: _paymentCtrl.text);
    if (mounted && cubit.state.done) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<RenewPlanCubit, RenewPlanState>(
      builder: (context, state) {
        final cubit = context.read<RenewPlanCubit>();
        return Scaffold(
          appBar: AppBar(title: const Text('Sell / renew plan')),
          body: state.loadingPlans
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: state.planId,
                        decoration: const InputDecoration(labelText: 'Plan'),
                        items: state.plans.map((p) => DropdownMenuItem(value: (p as Map)['_id'].toString(), child: Text(p['name'].toString()))).toList(),
                        onChanged: cubit.setPlanId,
                      ),
                      const SizedBox(height: 12),
                      TextField(controller: _discountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Discount (₹)')),
                      const SizedBox(height: 12),
                      TextField(controller: _paymentCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Payment collected now (₹, optional)')),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: state.method,
                        decoration: const InputDecoration(labelText: 'Method'),
                        items: paymentMethodsShort.map((m) => DropdownMenuItem(value: m, child: Text(m.toUpperCase()))).toList(),
                        onChanged: (v) => cubit.setMethod(v ?? state.method),
                      ),
                      if (state.error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(state.error!, style: TextStyle(color: c.danger))),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: state.saving ? null : () => _save(context),
                        child: state.saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Confirm'),
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}
