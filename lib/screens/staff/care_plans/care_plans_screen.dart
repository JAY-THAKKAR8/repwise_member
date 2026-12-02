import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'care_plan_detail_screen.dart';
import 'care_plans_cubit.dart';
import 'care_plans_repository.dart';

/// Diet/workout plans — a reusable free-text template assignable to members.
/// Web wraps one `CarePlansPage` component with a `kind` param for both its
/// Diet Plans and Workout Plans routes; this mirrors that with one screen.
class CarePlansScreen extends StatelessWidget {
  final String kind; // 'diet' | 'workout'
  final String title;
  const CarePlansScreen({super.key, required this.kind, required this.title});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CarePlansCubit(const CarePlansRepository(), kind)..load(),
      child: _CarePlansView(title: title),
    );
  }
}

class _CarePlansView extends StatelessWidget {
  final String title;
  const _CarePlansView({required this.title});

  Future<void> _createPlan(BuildContext context) async {
    final cubit = context.read<CarePlansCubit>();
    final nameCtrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('New ${cubit.kind} plan'),
        content: TextField(controller: nameCtrl, autofocus: true, decoration: const InputDecoration(labelText: 'Plan name')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, nameCtrl.text.trim()), child: const Text('Create')),
        ],
      ),
    );
    if (name == null || name.length < 2) return;
    await cubit.create(name);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<CarePlansCubit, CarePlansState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<CarePlansCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<CarePlansCubit>();
        if (state.loading && state.firstLoad) return const Center(child: CircularProgressIndicator());
        if (state.error != null && state.firstLoad) return Center(child: Text(state.error!, style: TextStyle(color: c.danger)));
        return Scaffold(
          appBar: AppBar(title: Text(title)),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'careplans-${cubit.kind}-fab',
            onPressed: () => _createPlan(context),
            icon: const Icon(Icons.add),
            label: const Text('New plan'),
          ),
          body: Column(
            children: [
              if (state.loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: cubit.load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (state.items.isEmpty) const EmptyRow('No plans yet.'),
                      ...state.items.map((p) {
                        final m = (p as Map).cast<String, dynamic>();
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                          child: ListTile(
                            title: Text(m['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text('${m['assignedCount'] ?? 0} assigned · updated ${formatDate(m['updatedAt'] as String?)}'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () async {
                              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CarePlanDetailScreen(id: m['_id'].toString())));
                              cubit.load();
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
