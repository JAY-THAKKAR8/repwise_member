import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../theme.dart';
import 'add_expense_cubit.dart';
import 'add_expense_repository.dart';
import 'expenses_screen.dart' show expenseCategories;

/// POST /expenses.
class AddExpenseSheet extends StatelessWidget {
  final AddExpenseRepository repository;
  const AddExpenseSheet({super.key, this.repository = const AddExpenseRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AddExpenseCubit(repository, initialCategory: expenseCategories.first),
      child: const _AddExpenseView(),
    );
  }
}

class _AddExpenseView extends StatefulWidget {
  const _AddExpenseView();
  @override
  State<_AddExpenseView> createState() => _AddExpenseViewState();
}

// Only manages TextEditingController lifecycle — never calls setState.
class _AddExpenseViewState extends State<_AddExpenseView> {
  final _descCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _vendorCtrl = TextEditingController();
  final _referenceCtrl = TextEditingController();

  @override
  void dispose() {
    _descCtrl.dispose();
    _amountCtrl.dispose();
    _vendorCtrl.dispose();
    _referenceCtrl.dispose();
    super.dispose();
  }

  Future<void> _save(BuildContext context) async {
    final cubit = context.read<AddExpenseCubit>();
    await cubit.save(description: _descCtrl.text, amountText: _amountCtrl.text, vendor: _vendorCtrl.text, reference: _referenceCtrl.text);
    if (mounted && cubit.state.done) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<AddExpenseCubit, AddExpenseState>(
      builder: (context, state) {
        final cubit = context.read<AddExpenseCubit>();
        return Scaffold(
          appBar: AppBar(title: const Text('Add expense')),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: state.category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: expenseCategories.map((e) => DropdownMenuItem(value: e, child: Text(e[0].toUpperCase() + e.substring(1)))).toList(),
                  onChanged: (v) => cubit.setCategory(v ?? state.category),
                ),
                const SizedBox(height: 12),
                TextField(controller: _descCtrl, decoration: const InputDecoration(labelText: 'Description')),
                const SizedBox(height: 12),
                TextField(controller: _amountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (₹)')),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${state.date.day}/${state.date.month}/${state.date.year}'),
                  trailing: const Icon(Icons.calendar_today, size: 18),
                  onTap: () async {
                    final picked = await showDatePicker(context: context, initialDate: state.date, firstDate: DateTime(2020), lastDate: DateTime.now());
                    if (picked != null) cubit.setDate(picked);
                  },
                ),
                TextField(controller: _vendorCtrl, decoration: const InputDecoration(labelText: 'Vendor')),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: state.method,
                  decoration: const InputDecoration(labelText: 'Method'),
                  items: addExpenseMethods.map((m) => DropdownMenuItem(value: m, child: Text(m.toUpperCase()))).toList(),
                  onChanged: (v) => cubit.setMethod(v ?? state.method),
                ),
                const SizedBox(height: 12),
                TextField(controller: _referenceCtrl, decoration: const InputDecoration(labelText: 'Reference (optional)')),
                if (state.error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(state.error!, style: TextStyle(color: c.danger))),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: state.saving ? null : () => _save(context),
                  child: state.saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save expense'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
