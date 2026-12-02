import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'add_equipment_screen.dart';
import 'equipment_cubit.dart';
import 'equipment_detail_screen.dart';
import 'equipment_repository.dart';

const equipmentCategories = ['cardio', 'strength_machine', 'free_weights', 'functional', 'recovery', 'other'];
const equipmentCategoryLabels = {'cardio': 'Cardio', 'strength_machine': 'Strength', 'free_weights': 'Free weights', 'functional': 'Functional', 'recovery': 'Recovery', 'other': 'Other'};
const equipmentStatuses = ['all', 'active', 'under_maintenance', 'retired'];

/// Equipment inventory — mirrors the mockup: 3 colored KPI tiles (due for
/// service/under repair/AMC ending), category filter chips, icon-chip rows
/// with a status pill + due date, lime "Add equipment" FAB. Backed by equipment.ts.
///
/// First module converted to Bloc/Cubit — see FLUTTER_MIGRATION_PLAN.md for
/// the pattern every other module follows: a Cubit holding one immutable
/// State, a Repository wrapping StaffApiClient, and this screen reduced to
/// BlocProvider/BlocConsumer with no setState and no direct API calls.
class EquipmentScreen extends StatelessWidget {
  // Overridable only so widget tests can inject a mock repository instead of
  // hitting StaffApiClient; production call sites never pass this.
  final EquipmentRepository repository;
  const EquipmentScreen({super.key, this.repository = const EquipmentRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => EquipmentCubit(repository)..load(),
      child: const _EquipmentView(),
    );
  }
}

class _EquipmentView extends StatefulWidget {
  const _EquipmentView();
  @override
  State<_EquipmentView> createState() => _EquipmentViewState();
}

class _EquipmentViewState extends State<_EquipmentView> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) context.read<EquipmentCubit>().loadMore();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<EquipmentCubit, EquipmentState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<EquipmentCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<EquipmentCubit>();
        // Only the very first load (no data to show yet) blocks the whole page —
        // a filter/search change afterwards keeps the header, FAB and current
        // list in place, with a thin progress line standing in for a full-screen
        // spinner wipe.
        if (state.loading && state.firstLoad) return const Center(child: CircularProgressIndicator());
        if (state.error != null && state.firstLoad) return Center(child: Text(state.error!, style: TextStyle(color: c.danger)));
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'equipment-fab',
            backgroundColor: RepwiseColors.lime,
            foregroundColor: RepwiseColors.plum,
            onPressed: () async {
              final added = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const AddEquipmentScreen()));
              if (added == true) cubit.load();
            },
            icon: const Icon(Icons.add),
            label: const Text('Add equipment', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          body: Column(
            children: [
              if (state.loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: cubit.load,
                  child: ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                    children: [
                      const Text('Equipment', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                      // Gym-wide count + value from the summary endpoint — state.total is
                      // the CURRENT FILTER's count, which read oddly next to the whole-gym
                      // value (e.g. "0 assets · ₹1,00,000 value" while filtered to a
                      // category with no matches).
                      Text(
                        '${state.summary['totalCount'] ?? state.total} assets · ${inr(((state.summary['totalAssetValue'] ?? 0) as num) / 100)} value',
                        style: TextStyle(color: c.muted, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 16),
                      Row(children: [
                        Expanded(child: _statTile(c, c.warnSoft, c.warn, '${state.summary['serviceOverdueCount'] ?? 0}', 'Due for service')),
                        const SizedBox(width: 10),
                        Expanded(child: _statTile(c, c.dangerSoft, c.danger, '${state.summary['underMaintenanceCount'] ?? 0}', 'Under repair')),
                        const SizedBox(width: 10),
                        Expanded(child: _statTile(c, c.accentSoft, c.accent, '${state.summary['expiringSoonCount'] ?? 0}', 'AMC ending')),
                      ]),
                      const SizedBox(height: 16),
                      TextField(
                        onChanged: cubit.setSearch,
                        decoration: const InputDecoration(hintText: 'Search name, asset tag, serial…', prefixIcon: Icon(Icons.search)),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 56,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          children: [
                            _categoryChip(c, cubit, state, '', 'All'),
                            ...equipmentCategories.map((cat) => _categoryChip(c, cubit, state, cat, equipmentCategoryLabels[cat]!)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 44,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          children: equipmentStatuses.map((s) => _statusChip(c, cubit, state, s)).toList(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (state.items.isEmpty) const EmptyRow('No equipment found.'),
                      ...state.items.map((e) {
                        final m = (e as Map).cast<String, dynamic>();
                        final overdue = (m['nextServiceDue'] ?? '').toString().isNotEmpty && (m['nextServiceDue'] as String).compareTo(DateTime.now().toIso8601String().substring(0, 10)) <= 0;
                        final status = m['status']?.toString() ?? '';
                        final (label, tone, dateLabel) = status == 'under_maintenance'
                            ? ('Under repair', BadgeTone.due, m['nextServiceDue'] != null ? 'Back ${formatDate(m['nextServiceDue'] as String?)}' : null)
                            : overdue
                                ? ('Service due', BadgeTone.expiring, 'Due ${formatDate(m['nextServiceDue'] as String?)}')
                                : status == 'retired'
                                    ? ('Retired', BadgeTone.expired, null)
                                    : ('Good', BadgeTone.active, m['nextServiceDue'] != null ? 'Service ${formatDate(m['nextServiceDue'] as String?)}' : null);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                          child: ListTile(
                            leading: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
                              child: Icon(Icons.fitness_center, color: c.accent, size: 20),
                            ),
                            title: Text(m['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text('${m['assetTag'] ?? ''} · ${m['location'] ?? equipmentCategoryLabels[m['category']] ?? ''}'),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                StatusBadge(label: label, tone: tone),
                                if (dateLabel != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(dateLabel, style: TextStyle(color: c.muted, fontSize: 11))),
                              ],
                            ),
                            onTap: () async {
                              final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EquipmentDetailScreen(id: m['_id'].toString())));
                              if (changed == true) cubit.load();
                            },
                          ),
                        );
                      }),
                      if (state.hasMore) const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _categoryChip(RepwiseColorSet c, EquipmentCubit cubit, EquipmentState state, String value, String label) {
    final selected = state.category == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        selected: selected,
        showCheckmark: false,
        selectedColor: RepwiseColors.plum,
        labelStyle: TextStyle(color: selected ? Colors.white : c.ink, fontSize: 14, fontWeight: FontWeight.w600),
        onSelected: (_) => cubit.setCategory(value),
      ),
    );
  }

  Widget _statusChip(RepwiseColorSet c, EquipmentCubit cubit, EquipmentState state, String value) {
    final selected = state.status == value;
    final label = {'all': 'All status', 'active': 'Active', 'under_maintenance': 'Under repair', 'retired': 'Retired'}[value] ?? value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        selected: selected,
        showCheckmark: false,
        selectedColor: c.accentSoft,
        labelStyle: TextStyle(color: selected ? c.accent : c.muted, fontSize: 13, fontWeight: FontWeight.w600),
        onSelected: (_) => cubit.setStatus(value),
      ),
    );
  }

  Widget _statTile(RepwiseColorSet c, Color bg, Color fg, String value, String label) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(RepwiseRadius.md)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: fg)),
          const SizedBox(height: 2),
          // Fixed 2-line box so all three tiles stay the same height
          // regardless of whether their label wraps ("Due for service" vs "AMC ending").
          SizedBox(
            height: 32,
            child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg, height: 1.25)),
          ),
        ],
      ),
    );
  }
}
