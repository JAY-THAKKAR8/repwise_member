import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'assign_members_cubit.dart';
import 'care_plans_repository.dart';

/// Replaces the full assigned-member list for a plan (checked = assigned) —
/// matches the backend's PUT /:id/assign semantics (simpler than add/remove
/// calls for staff to reason about).
class AssignMembersSheet extends StatelessWidget {
  final String planId;
  final List<dynamic> initiallyAssigned; // [{_id,name,phone,code}]
  final CarePlansRepository repository;
  const AssignMembersSheet({super.key, required this.planId, required this.initiallyAssigned, this.repository = const CarePlansRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AssignMembersCubit(repository, planId, initiallyAssigned: initiallyAssigned),
      child: const _AssignMembersView(),
    );
  }
}

class _AssignMembersView extends StatefulWidget {
  const _AssignMembersView();
  @override
  State<_AssignMembersView> createState() => _AssignMembersViewState();
}

// Only manages the search box's TextEditingController lifecycle — never
// calls setState; all real state lives in AssignMembersCubit.
class _AssignMembersViewState extends State<_AssignMembersView> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<AssignMembersCubit, AssignMembersState>(
      builder: (context, state) {
        final cubit = context.read<AssignMembersCubit>();
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(left: 16, right: 16, top: 16, bottom: MediaQuery.of(context).viewInsets.bottom + 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Assign to members', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('${state.selected.length} selected', style: TextStyle(color: c.muted)),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchCtrl,
                  decoration: const InputDecoration(hintText: 'Search name, phone or code', prefixIcon: Icon(Icons.search)),
                  onChanged: cubit.search,
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 320,
                  child: state.searching
                      ? const Center(child: CircularProgressIndicator())
                      : ListView(
                          children: [
                            if (state.search.isEmpty && state.selected.isNotEmpty) ...state.selected.values.map((m) => _row(c, cubit, state, m)),
                            if (state.search.isEmpty && state.selected.isEmpty) const EmptyRow('Search to assign members.'),
                            if (state.search.isNotEmpty)
                              if (state.results.isEmpty) const EmptyRow('No members found.') else ...state.results.map((m) => _row(c, cubit, state, (m as Map).cast<String, dynamic>())),
                          ],
                        ),
                ),
                if (state.error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(state.error!, style: TextStyle(color: c.danger))),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: state.saving
                      ? null
                      : () async {
                          await cubit.save();
                          if (context.mounted && cubit.state.done) Navigator.of(context).pop(true);
                        },
                  child: state.saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _row(RepwiseColorSet c, AssignMembersCubit cubit, AssignMembersState state, Map<String, dynamic> m) {
    final id = m['_id'].toString();
    final checked = state.selected.containsKey(id);
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      value: checked,
      title: Text(m['name']?.toString() ?? ''),
      subtitle: Text('${m['phone'] ?? ''} · ${m['code'] ?? ''}'),
      onChanged: (_) => cubit.toggle(m),
    );
  }
}
