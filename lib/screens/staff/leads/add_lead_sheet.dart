import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../theme.dart';
import 'add_lead_cubit.dart';
import 'add_lead_repository.dart';

/// POST /leads.
class AddLeadSheet extends StatelessWidget {
  final AddLeadRepository repository;
  const AddLeadSheet({super.key, this.repository = const AddLeadRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AddLeadCubit(repository),
      child: const _AddLeadView(),
    );
  }
}

class _AddLeadView extends StatefulWidget {
  const _AddLeadView();
  @override
  State<_AddLeadView> createState() => _AddLeadViewState();
}

// Only manages TextEditingController lifecycle — never calls setState.
class _AddLeadViewState extends State<_AddLeadView> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _interestCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _interestCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save(BuildContext context) async {
    final cubit = context.read<AddLeadCubit>();
    await cubit.save(name: _nameCtrl.text, phone: _phoneCtrl.text, interest: _interestCtrl.text, note: _noteCtrl.text);
    if (mounted && cubit.state.done) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<AddLeadCubit, AddLeadState>(
      builder: (context, state) {
        final cubit = context.read<AddLeadCubit>();
        return Scaffold(
          appBar: AppBar(title: const Text('Add enquiry')),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
                const SizedBox(height: 12),
                TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: state.source,
                  decoration: const InputDecoration(labelText: 'Source'),
                  items: leadSources.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                  onChanged: (v) => cubit.setSource(v ?? state.source),
                ),
                const SizedBox(height: 12),
                TextField(controller: _interestCtrl, decoration: const InputDecoration(labelText: 'Interest')),
                const SizedBox(height: 12),
                TextField(controller: _noteCtrl, decoration: const InputDecoration(labelText: 'Note'), maxLines: 2),
                if (state.error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(state.error!, style: TextStyle(color: c.danger))),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: state.saving ? null : () => _save(context),
                  child: state.saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Add enquiry'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
