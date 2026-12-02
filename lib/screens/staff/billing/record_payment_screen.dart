import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../format.dart';
import '../../../theme.dart';
import 'record_payment_cubit.dart';
import 'record_payment_repository.dart';

const billingMethods = ['cash', 'card', 'upi', 'bank'];

/// Picks one of the member's open invoices and records a payment against it
/// (POST /billing/invoices/:id/payments).
class RecordPaymentScreen extends StatelessWidget {
  final String memberId;
  final String memberName;
  final RecordPaymentRepository repository;
  const RecordPaymentScreen({super.key, required this.memberId, required this.memberName, this.repository = const RecordPaymentRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => RecordPaymentCubit(repository)..load(memberName),
      child: _RecordPaymentView(memberName: memberName),
    );
  }
}

class _RecordPaymentView extends StatefulWidget {
  final String memberName;
  const _RecordPaymentView({required this.memberName});
  @override
  State<_RecordPaymentView> createState() => _RecordPaymentViewState();
}

// Only manages TextEditingController lifecycle — never calls setState.
class _RecordPaymentViewState extends State<_RecordPaymentView> {
  final _amountCtrl = TextEditingController();

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(BuildContext context) async {
    final cubit = context.read<RecordPaymentCubit>();
    await cubit.submit(_amountCtrl.text);
    if (mounted && cubit.state.done) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<RecordPaymentCubit, RecordPaymentState>(
      builder: (context, state) {
        final cubit = context.read<RecordPaymentCubit>();
        return Scaffold(
          appBar: AppBar(title: Text('Record payment — ${widget.memberName}')),
          body: state.loading
              ? const Center(child: CircularProgressIndicator())
              : Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (state.invoices.isEmpty) Text('No open invoice found for this member.', style: TextStyle(color: c.muted)),
                      ...state.invoices.map((e) {
                        final inv = (e as Map).cast<String, dynamic>();
                        final selected = state.selected?['_id'] == inv['_id'];
                        return Card(
                          color: selected ? c.accentSoft : null,
                          child: ListTile(
                            title: Text((inv['number'] ?? '').toString()),
                            subtitle: Text('Balance: ${inr(((inv['balance'] ?? inv['total'] ?? 0) as num) / 100)}'),
                            onTap: () => cubit.selectInvoice(inv),
                          ),
                        );
                      }),
                      const SizedBox(height: 16),
                      TextField(controller: _amountCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Amount (₹)')),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: state.method,
                        decoration: const InputDecoration(labelText: 'Method'),
                        items: billingMethods.map((m) => DropdownMenuItem(value: m, child: Text(m.toUpperCase()))).toList(),
                        onChanged: (v) => cubit.setMethod(v ?? 'cash'),
                      ),
                      if (state.error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(state.error!, style: TextStyle(color: c.danger))),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: (state.selected != null && !state.submitting) ? () => _submit(context) : null,
                        child: state.submitting ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Record payment'),
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}
