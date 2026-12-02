import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../theme.dart';
import 'new_invoice_cubit.dart';
import 'new_invoice_repository.dart';
import 'record_payment_screen.dart' show billingMethods;

class _Line {
  final descCtrl = TextEditingController();
  final qtyCtrl = TextEditingController(text: '1');
  final priceCtrl = TextEditingController(text: '0');

  void dispose() {
    descCtrl.dispose();
    qtyCtrl.dispose();
    priceCtrl.dispose();
  }
}

/// Ad-hoc invoice (supplements, PT add-on, locker, etc) — POST /billing/invoices.
class NewInvoiceScreen extends StatelessWidget {
  final NewInvoiceRepository repository;
  const NewInvoiceScreen({super.key, this.repository = const NewInvoiceRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NewInvoiceCubit(repository),
      child: const _NewInvoiceView(),
    );
  }
}

class _NewInvoiceView extends StatefulWidget {
  const _NewInvoiceView();
  @override
  State<_NewInvoiceView> createState() => _NewInvoiceViewState();
}

// Line-item controllers and the search box's controller live here (free text
// can't live cheaply in Equatable state) — but their list length just follows
// NewInvoiceCubit's lineCount, and this never calls setState.
class _NewInvoiceViewState extends State<_NewInvoiceView> {
  final _searchCtrl = TextEditingController();
  final _paymentCtrl = TextEditingController();
  final List<_Line> _lines = [_Line()];

  @override
  void dispose() {
    _searchCtrl.dispose();
    _paymentCtrl.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  void _syncLines(int lineCount) {
    while (_lines.length < lineCount) {
      _lines.add(_Line());
    }
  }

  Future<void> _save(BuildContext context) async {
    final cubit = context.read<NewInvoiceCubit>();
    final lines = _lines
        .where((l) => l.descCtrl.text.trim().isNotEmpty)
        .map((l) => {
              'description': l.descCtrl.text.trim(),
              'qty': int.tryParse(l.qtyCtrl.text) ?? 1,
              'unitPrice': ((double.tryParse(l.priceCtrl.text) ?? 0) * 100).round(),
            })
        .toList();
    await cubit.save(lines: lines, paymentText: _paymentCtrl.text);
    if (mounted && cubit.state.done) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<NewInvoiceCubit, NewInvoiceState>(
      builder: (context, state) {
        final cubit = context.read<NewInvoiceCubit>();
        _syncLines(state.lineCount);
        return Scaffold(
          appBar: AppBar(title: const Text('New invoice')),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (state.member == null) ...[
                  TextField(controller: _searchCtrl, onChanged: cubit.searchChanged, decoration: const InputDecoration(labelText: 'Search member', prefixIcon: Icon(Icons.search))),
                  ...state.results.map((r) {
                    final m = (r as Map).cast<String, dynamic>();
                    return ListTile(title: Text(m['name']?.toString() ?? ''), subtitle: Text(m['phone']?.toString() ?? ''), onTap: () => cubit.pickMember(m));
                  }),
                ] else
                  ListTile(
                    title: Text(state.member!['name']?.toString() ?? ''),
                    subtitle: Text(state.member!['phone']?.toString() ?? ''),
                    trailing: TextButton(onPressed: cubit.clearMember, child: const Text('Change')),
                  ),
                const Divider(height: 24),
                Text('Line items', style: Theme.of(context).textTheme.titleMedium),
                for (var i = 0; i < state.lineCount; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(children: [
                      Expanded(flex: 3, child: TextField(controller: _lines[i].descCtrl, decoration: const InputDecoration(labelText: 'Description'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: _lines[i].qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Qty'))),
                      const SizedBox(width: 8),
                      Expanded(flex: 2, child: TextField(controller: _lines[i].priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price ₹'))),
                    ]),
                  ),
                TextButton(onPressed: cubit.addLine, child: const Text('+ Add line')),
                const Divider(height: 24),
                TextField(controller: _paymentCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Payment collected now (₹, optional)')),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: state.method,
                  decoration: const InputDecoration(labelText: 'Method'),
                  items: billingMethods.map((m) => DropdownMenuItem(value: m, child: Text(m.toUpperCase()))).toList(),
                  onChanged: (v) => cubit.setMethod(v ?? state.method),
                ),
                if (state.error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(state.error!, style: TextStyle(color: c.danger))),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: state.saving ? null : () => _save(context),
                  child: state.saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Create invoice'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
