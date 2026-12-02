import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import '../staff_session.dart';
import 'inventory_repository.dart';
import 'suppliers_cubit.dart';

class SuppliersTab extends StatelessWidget {
  final InventoryRepository repository;
  const SuppliersTab({super.key, this.repository = const InventoryRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SuppliersCubit(repository)..load(),
      child: const _SuppliersView(),
    );
  }
}

Future<void> showAddSupplierSheet(BuildContext context) async {
  final cubit = context.read<SuppliersCubit>();
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final notesCtrl = TextEditingController();
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('New supplier'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
          const SizedBox(height: 12),
          TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
          const SizedBox(height: 12),
          TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'Notes')),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
        TextButton(
          onPressed: () async {
            final ok = await cubit.add(name: nameCtrl.text, phone: phoneCtrl.text, notes: notesCtrl.text);
            if (ok) Navigator.pop(dialogContext);
          },
          child: const Text('Add supplier'),
        ),
      ],
    ),
  );
}

class _SuppliersView extends StatelessWidget {
  const _SuppliersView();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final canWrite = StaffSession.instance.can('inventory.write');
    return BlocConsumer<SuppliersCubit, SuppliersState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<SuppliersCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<SuppliersCubit>();
        if (state.loading && state.firstLoad) return const Center(child: CircularProgressIndicator());
        if (state.error != null && state.firstLoad) return Center(child: Text(state.error!, style: TextStyle(color: c.danger)));
        return RefreshIndicator(
          onRefresh: cubit.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: [
              if (canWrite)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(icon: const Icon(Icons.add, size: 16), label: const Text('New supplier'), onPressed: () => showAddSupplierSheet(context)),
                  ),
                ),
              if (state.items.isEmpty) const EmptyRow('No suppliers yet.'),
              ...state.items.map((s) {
                final m = (s as Map).cast<String, dynamic>();
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                  child: ListTile(
                    title: Text(m['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${(m['phone'] ?? '').toString().isEmpty ? '—' : m['phone']}${(m['notes'] ?? '').toString().isNotEmpty ? ' · ${m['notes']}' : ''}'),
                    trailing: canWrite
                        ? TextButton(
                            onPressed: () => cubit.remove(m['_id'].toString()),
                            style: TextButton.styleFrom(foregroundColor: c.danger),
                            child: const Text('Remove'),
                          )
                        : null,
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }
}
