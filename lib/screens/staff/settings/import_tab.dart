import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'import_cubit.dart';
import 'import_repository.dart';

/// CSV bulk member import — mirrors web's settings/tabs/import.tsx
/// (members.ts POST /members/import). Existing members only, no invoices.
class ImportTab extends StatelessWidget {
  final ImportRepository repository;
  const ImportTab({super.key, this.repository = const ImportRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ImportCubit(repository),
      child: const _ImportView(),
    );
  }
}

class _ImportView extends StatelessWidget {
  const _ImportView();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<ImportCubit, ImportState>(
      builder: (context, state) {
        final cubit = context.read<ImportCubit>();
        final mapped = state.mapped;
        final failedIndices = <int>[
          for (var i = 0; i < mapped.length; i++)
            if (state.results[i] != null && state.results[i]!['ok'] != true && state.results[i]!['error'] != 'Phone already exists') i,
        ];
        final done = state.results.isNotEmpty && !state.importing;
        final canImport = state.map.containsKey('name') && state.map.containsKey('phone') && !state.importing && !done;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Bring your register across', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
              'Export your Excel sheet as CSV and upload it. Dates can be DD/MM/YYYY. Existing plans and dues come across; no new invoices are created.',
              style: TextStyle(color: c.muted, fontSize: 13),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(onPressed: state.importing ? null : cubit.pickFile, icon: const Icon(Icons.upload_file_outlined), label: const Text('Upload CSV')),
            if (state.rows.length > 1) ...[
              const SizedBox(height: 20),
              Text('${state.body.length} rows found', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              Text('Match your columns, check the preview, then import.', style: TextStyle(color: c.muted, fontSize: 12.5)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: importFields.map((f) {
                  return SizedBox(
                    width: 160,
                    child: DropdownButtonFormField<int?>(
                      initialValue: state.map[f.key],
                      decoration: InputDecoration(labelText: f.label),
                      items: [
                        const DropdownMenuItem<int?>(value: null, child: Text('Not in file')),
                        ...state.header.asMap().entries.map((e) => DropdownMenuItem<int?>(value: e.key, child: Text(e.value.isEmpty ? 'Column ${e.key + 1}' : e.value, overflow: TextOverflow.ellipsis))),
                      ],
                      onChanged: state.importing ? null : (v) => cubit.setColumn(f.key, v),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                child: Column(
                  children: [
                    for (var i = 0; i < mapped.length && i < 50; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        child: Row(children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(mapped[i]['name']?.toString().isEmpty ?? true ? '(no name)' : mapped[i]['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text('${mapped[i]['phone']} · ${mapped[i]['planName']}', style: TextStyle(color: c.muted, fontSize: 12.5)),
                              ],
                            ),
                          ),
                          if (state.results[i] != null)
                            StatusBadge(
                              label: state.results[i]!['ok'] == true
                                  ? 'Imported'
                                  : state.results[i]!['error'] == 'Phone already exists'
                                      ? 'Already in system'
                                      : (state.results[i]!['error']?.toString() ?? 'Failed'),
                              tone: state.results[i]!['ok'] == true || state.results[i]!['error'] == 'Phone already exists' ? BadgeTone.active : BadgeTone.due,
                            )
                          else if (state.importing)
                            Text('Waiting…', style: TextStyle(color: c.muted, fontSize: 12)),
                        ]),
                      ),
                    if (mapped.length > 50) Padding(padding: const EdgeInsets.all(10), child: Text('+ ${mapped.length - 50} more rows (shown during import)', style: TextStyle(color: c.muted, fontSize: 12))),
                  ],
                ),
              ),
              if (state.importing) ...[
                const SizedBox(height: 14),
                Text('Importing ${state.done} of ${state.total}…', style: TextStyle(color: c.muted, fontSize: 13)),
                const SizedBox(height: 6),
                ClipRRect(borderRadius: BorderRadius.circular(999), child: LinearProgressIndicator(value: state.total == 0 ? 0 : state.done / state.total, minHeight: 6)),
              ],
              const SizedBox(height: 14),
              Text(
                done
                    ? (failedIndices.isNotEmpty
                        ? '${failedIndices.length} row${failedIndices.length == 1 ? '' : 's'} failed — fix the data if needed, then retry just those.'
                        : 'Members with a phone number that already exists are skipped, not duplicated.')
                    : 'Members with a phone number that already exists are skipped.',
                style: TextStyle(color: c.muted, fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              Row(children: [
                if (done && failedIndices.isNotEmpty) ...[
                  Expanded(child: OutlinedButton(onPressed: () => cubit.runImport(failedIndices), child: Text('Retry ${failedIndices.length} failed'))),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: ElevatedButton(
                    onPressed: canImport ? () => cubit.runImport(List.generate(mapped.length, (i) => i)) : null,
                    child: state.importing
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text('Import ${mapped.length} members'),
                  ),
                ),
              ]),
            ],
          ],
        );
      },
    );
  }
}
