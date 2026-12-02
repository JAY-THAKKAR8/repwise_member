import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'macro_plan_detail_screen.dart';
import 'macro_plans_cubit.dart';
import 'macro_plans_repository.dart';

/// Macro/calorie-tracked diet plans list — templates vs assigned-to-members,
/// mirrors web's MacroPlansList. See macro_plans_repository.dart for why this
/// is a separate module from carePlans' simple "Diet plans"/"Workout plans".
class MacroPlansScreen extends StatelessWidget {
  final String memberId;
  final String memberName;
  const MacroPlansScreen({super.key, this.memberId = '', this.memberName = ''});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MacroPlansCubit(const MacroPlansRepository(), memberId: memberId)..load(),
      child: _MacroPlansView(memberId: memberId, memberName: memberName),
    );
  }
}

class _MacroPlansView extends StatelessWidget {
  final String memberId;
  final String memberName;
  const _MacroPlansView({required this.memberId, required this.memberName});

  Future<void> _createPlan(BuildContext context) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => MacroPlanDetailScreen(id: null, memberId: memberId)));
    if (changed == true) context.read<MacroPlansCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<MacroPlansCubit, MacroPlansState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<MacroPlansCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<MacroPlansCubit>();
        if (state.loading && state.firstLoad) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        if (state.error != null && state.firstLoad) return Scaffold(body: Center(child: Text(state.error!, style: TextStyle(color: c.danger))));
        return Scaffold(
          appBar: AppBar(title: const Text('Macro plans')),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'macroplans-fab',
            onPressed: () => _createPlan(context),
            icon: const Icon(Icons.add),
            label: const Text('New macro plan'),
          ),
          body: Column(
            children: [
              if (memberName.isNotEmpty)
                Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Text('Showing plans for $memberName', style: TextStyle(color: c.muted, fontSize: 13))),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'templates', label: Text('Templates')),
                          ButtonSegment(value: 'assigned', label: Text('Assigned to members')),
                        ],
                        selected: {state.scope},
                        onSelectionChanged: (s) => cubit.setScope(s.first),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      decoration: const InputDecoration(hintText: 'Search title…', prefixIcon: Icon(Icons.search), isDense: true),
                      onChanged: cubit.setSearch,
                    ),
                  ],
                ),
              ),
              if (state.loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: cubit.load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                    children: [
                      if (state.items.isEmpty)
                        EmptyRow(state.scope == 'templates' ? 'No templates yet.' : 'No plans assigned yet.')
                      else
                        ...state.items.map((p) {
                          final m = (p as Map).cast<String, dynamic>();
                          final member = (m['memberId'] is Map) ? (m['memberId'] as Map).cast<String, dynamic>() : null;
                          final calorie = (m['calorieTarget'] ?? 0) as num;
                          final protein = (m['proteinTarget'] ?? 0) as num;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                            child: ListTile(
                              title: Text(m['title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text(
                                '${dietGoalLabels[m['goal']] ?? ''}'
                                '${member != null ? ' · ${member['name']}' : ''}'
                                '${calorie > 0 || protein > 0 ? ' · ${calorie > 0 ? '$calorie kcal' : ''}${calorie > 0 && protein > 0 ? ', ' : ''}${protein > 0 ? '${protein}g protein' : ''}' : ''}',
                              ),
                              trailing: StatusBadge.fromStatus(m['status']?.toString() ?? 'active'),
                              onTap: () async {
                                final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => MacroPlanDetailScreen(id: m['_id'].toString(), memberId: memberId)));
                                if (changed == true) cubit.load();
                              },
                            ),
                          );
                        }),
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
}
