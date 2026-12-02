import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'members/admission_screen.dart';
import 'members_cubit.dart';
import 'members_repository.dart';
import 'staff_member_detail_screen.dart';
import 'staff_session.dart';

const memberStatusTabs = ['all', 'expiring', 'due', 'frozen', 'expired', 'archived'];
const memberStatusLabels = {'all': 'All', 'expiring': 'Expiring 7d', 'due': 'Dues', 'frozen': 'Frozen', 'expired': 'Expired', 'archived': 'Archived'};

/// Members list — mirrors the mockup: bold header + total/active subtitle,
/// pill search bar, solid-dark "All" chip + outlined count chips, status-pill
/// rows, lime "New admission" FAB. Backed by GET/POST /api/members.
/// Bloc/Cubit-converted.
class StaffMembersScreen extends StatelessWidget {
  const StaffMembersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MembersCubit(const MembersRepository())..load(),
      child: const _MembersView(),
    );
  }
}

class _MembersView extends StatefulWidget {
  const _MembersView();
  @override
  State<_MembersView> createState() => _MembersViewState();
}

class _MembersViewState extends State<_MembersView> {
  final _searchCtrl = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => context.read<MembersCubit>().setSearch(q));
  }

  void _onScroll() {
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) context.read<MembersCubit>().loadMore();
  }

  Future<void> _bulkAction(BuildContext context, bool archived) async {
    final cubit = context.read<MembersCubit>();
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(archived ? 'Archive ${cubit.state.selected.length} member(s)?' : 'Restore ${cubit.state.selected.length} member(s)?'),
        content: TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm')),
        ],
      ),
    );
    if (confirmed != true || reasonCtrl.text.trim().length < 3) return;
    cubit.bulkArchive(archived, reasonCtrl.text.trim());
  }

  Future<void> _bulkDelete(BuildContext context) async {
    final cubit = context.read<MembersCubit>();
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${cubit.state.selected.length} member(s) permanently?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('This cannot be undone. Members with billing history will be skipped.', style: TextStyle(color: context.colors.muted, fontSize: 13)),
            const SizedBox(height: 12),
            TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirmed != true || reasonCtrl.text.trim().length < 3) return;
    cubit.bulkDelete(reasonCtrl.text.trim());
  }

  String _statusLabel(String status) => switch (status) {
        'active' => 'Active',
        'expiring' => 'Ends tmrw',
        'frozen' => 'Frozen',
        'expired' => 'Expired',
        _ => 'No plan',
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<MembersCubit, MembersState>(
      listenWhen: (prev, next) => (prev.snackbarError != next.snackbarError && next.snackbarError != null) || (prev.toast != next.toast && next.toast != null),
      listener: (context, state) {
        final cubit = context.read<MembersCubit>();
        if (state.snackbarError != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
          cubit.clearSnackbarError();
        }
        if (state.toast != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.toast!)));
          cubit.clearToast();
        }
      },
      builder: (context, state) {
        final cubit = context.read<MembersCubit>();
        return Scaffold(
          floatingActionButton: state.selecting
              ? null
              : FloatingActionButton.extended(
                  heroTag: 'members-fab',
                  backgroundColor: RepwiseColors.lime,
                  foregroundColor: RepwiseColors.plum,
                  onPressed: () async {
                    final added = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const AdmissionScreen()));
                    if (added == true) cubit.load();
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('New admission', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Members', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                          Text('${state.total} total · ${state.counts['active'] ?? 0} active', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    IconButton.outlined(icon: Icon(state.selecting ? Icons.close : Icons.checklist), onPressed: cubit.toggleSelecting),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: _onSearchChanged,
                  decoration: const InputDecoration(hintText: 'Search by name, +91 phone or code', prefixIcon: Icon(Icons.search)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: state.sort,
                      decoration: const InputDecoration(labelText: 'Sort', isDense: true),
                      items: const [
                        DropdownMenuItem(value: 'recent', child: Text('Newest first')),
                        DropdownMenuItem(value: 'name', child: Text('Name A–Z')),
                        DropdownMenuItem(value: 'end', child: Text('Expiry date')),
                        DropdownMenuItem(value: 'due', child: Text('Highest due')),
                      ],
                      onChanged: (v) => cubit.setSort(v ?? 'recent'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  DateRangeButton(from: state.joinFrom, to: state.joinTo, onChanged: (r) => cubit.setJoinRange(r.from, r.to)),
                ]),
              ),
              SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  children: memberStatusTabs.map((s) {
                    final selected = state.status == s;
                    final count = state.counts[s];
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(count != null ? '${memberStatusLabels[s]} $count' : memberStatusLabels[s]!, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        selected: selected,
                        showCheckmark: false,
                        selectedColor: RepwiseColors.plum,
                        labelStyle: TextStyle(color: selected ? Colors.white : c.ink, fontSize: 14, fontWeight: FontWeight.w600),
                        onSelected: (_) => cubit.setStatus(s),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              if (state.selecting && state.selected.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Text('${state.selected.length} selected'),
                      const Spacer(),
                      if (state.status == 'archived') ...[
                        TextButton(onPressed: () => _bulkAction(context, false), child: const Text('Restore')),
                        if (StaffSession.instance.can('members.delete')) TextButton(onPressed: () => _bulkDelete(context), child: const Text('Delete permanently', style: TextStyle(color: Colors.red))),
                      ] else
                        TextButton(onPressed: () => _bulkAction(context, true), child: const Text('Archive')),
                    ],
                  ),
                ),
              if (state.loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: state.loading && state.firstLoad
                    ? const Center(child: CircularProgressIndicator())
                    : state.error != null && state.firstLoad
                        ? Center(child: Text(state.error!, style: TextStyle(color: c.danger)))
                        : RefreshIndicator(
                            onRefresh: cubit.load,
                            child: ListView.builder(
                              controller: _scroll,
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                              itemCount: state.items.isEmpty ? 1 : state.items.length + (state.hasMore ? 1 : 0),
                              itemBuilder: (context, i) {
                                if (state.items.isEmpty) return const EmptyRow('No members match this filter.');
                                if (i >= state.items.length) {
                                  return const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
                                }
                                final m = (state.items[i] as Map).cast<String, dynamic>();
                                final id = (m['_id'] ?? '').toString();
                                final due = ((m['due'] ?? 0) as num) / 100;
                                final name = (m['name'] ?? '').toString();
                                final current = (m['current'] as Map?)?.cast<String, dynamic>();
                                final status = due > 0 ? 'due' : (current?['status']?.toString() ?? 'none');
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                    leading: state.selecting ? Checkbox(value: state.selected.contains(id), onChanged: (v) => cubit.toggleSelected(id)) : InitialsAvatar(name: name),
                                    title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    subtitle: Text('${current?['planName'] ?? 'No plan'} · ${m['code'] ?? ''}'),
                                    trailing: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        StatusBadge(label: due > 0 ? '${inr(due)} due' : _statusLabel(status), tone: StatusBadge.fromStatus(status).tone),
                                        if (current?['end'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('till ${formatDate(current!['end'] as String?)}', style: TextStyle(color: c.muted, fontSize: 11))),
                                      ],
                                    ),
                                    onTap: state.selecting
                                        ? () => cubit.toggleSelected(id)
                                        : () async {
                                            final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => StaffMemberDetailScreen(memberId: id)));
                                            if (changed == true) cubit.load();
                                          },
                                  ),
                                );
                              },
                            ),
                          ),
              ),
            ],
          ),
        );
      },
    );
  }
}
