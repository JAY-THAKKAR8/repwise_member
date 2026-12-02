import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import '../plans/plans_screen.dart' show planColorSwatches;
import 'class_form_screen.dart';
import 'classes_cubit.dart';
import 'classes_repository.dart';

const classDayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const classDayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Recurring weekly group-fitness classes (Zumba, yoga, etc.) — schedule,
/// enrollment and per-class billing. Mirrors apps/web's /classes page: a
/// weekly schedule (web shows 7 columns side by side; here, stacked day
/// sections scroll vertically to fit a phone) plus a "New class" FAB.
/// Backed by apps/api/src/routes/classes.ts.
class ClassesScreen extends StatelessWidget {
  // Overridable only so widget tests can inject a mock repository instead of
  // hitting StaffApiClient; production call sites never pass this.
  final ClassesRepository repository;
  const ClassesScreen({super.key, this.repository = const ClassesRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ClassesCubit(repository)..load(),
      child: const _ClassesView(),
    );
  }
}

class _ClassesView extends StatelessWidget {
  const _ClassesView();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<ClassesCubit, ClassesState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<ClassesCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<ClassesCubit>();
        return Scaffold(
          appBar: AppBar(title: const Text('Classes')),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'classes-fab',
            backgroundColor: RepwiseColors.lime,
            foregroundColor: RepwiseColors.plum,
            onPressed: () async {
              final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ClassFormScreen(allClasses: state.items)));
              if (changed == true) cubit.load();
            },
            icon: const Icon(Icons.add),
            label: const Text('New class', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          body: state.loading && state.firstLoad
              ? const Center(child: CircularProgressIndicator())
              : state.error != null && state.firstLoad
                  ? Center(child: Text(state.error!, style: TextStyle(color: c.danger)))
                  : RefreshIndicator(onRefresh: cubit.load, child: _body(context, c, state, cubit)),
        );
      },
    );
  }

  Widget _body(BuildContext context, RepwiseColorSet c, ClassesState state, ClassesCubit cubit) {
    final items = state.items;
    final enrolled = items.fold<int>(0, (s, cl) => s + (((cl as Map)['enrolled'] ?? 0) as num).toInt());
    final notBilled = items.fold<int>(0, (s, cl) => s + (((cl as Map)['notBilledThisMonth'] ?? 0) as num).toInt());
    final todayIndex = (DateTime.now().weekday - 1) % 7;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
      children: [
        if (state.loading) const Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator(minHeight: 2)),
        if (items.isNotEmpty) ...[
          Row(children: [
            Expanded(child: _statTile(c, 'Classes', '${items.length}')),
            const SizedBox(width: 10),
            Expanded(child: _statTile(c, 'Active enrollments', '$enrolled')),
            const SizedBox(width: 10),
            Expanded(child: _statTile(c, 'Not billed', '$notBilled', warn: notBilled > 0)),
          ]),
          const SizedBox(height: 16),
        ],
        if (items.isEmpty)
          const EmptyRow('No classes yet. Add your first recurring class to see it on the weekly schedule.')
        else
          ...List.generate(7, (day) {
            final dayClasses = items.where((cl) => (cl as Map)['day'] == day).toList()..sort((a, b) => ((a as Map)['start'] as String).compareTo(((b as Map))['start'] as String));
            final isToday = day == todayIndex;
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text(classDayNames[day], style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: isToday ? c.accent : c.ink)),
                    if (isToday) Padding(padding: const EdgeInsets.only(left: 6), child: StatusBadge(label: 'Today', tone: BadgeTone.frozen)),
                  ]),
                  const SizedBox(height: 6),
                  if (dayClasses.isEmpty)
                    Text('No classes', style: TextStyle(color: c.muted, fontSize: 12.5))
                  else
                    ...dayClasses.map((cl) => _classCard(context, c, cubit, state, (cl as Map).cast<String, dynamic>())),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _classCard(BuildContext context, RepwiseColorSet c, ClassesCubit cubit, ClassesState state, Map<String, dynamic> cl) {
    final notBilled = ((cl['notBilledThisMonth'] ?? 0) as num).toInt();
    final enrolled = ((cl['enrolled'] ?? 0) as num).toInt();
    final capacity = ((cl['capacity'] ?? 0) as num).toInt();
    final price = ((cl['price'] ?? 0) as num).toInt();
    final swatch = planColorSwatches[cl['color']] ?? c.accent;
    return GestureDetector(
      onTap: () async {
        final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ClassFormScreen(classItem: cl, allClasses: state.items)));
        if (changed == true) cubit.load();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(RepwiseRadius.sm),
          border: Border.all(color: c.line),
        ),
        child: Row(children: [
          Container(width: 4, height: 36, decoration: BoxDecoration(color: swatch, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(child: Text(cl['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13), overflow: TextOverflow.ellipsis)),
                  if (notBilled > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: c.warnSoft, borderRadius: BorderRadius.circular(999)),
                      child: Text('$notBilled', style: TextStyle(color: c.warn, fontSize: 10, fontWeight: FontWeight.w700)),
                    ),
                ]),
                Text('${cl['start']}–${cl['end']}', style: TextStyle(color: c.muted, fontSize: 12)),
                Text(
                  '$enrolled${capacity > 0 ? '/$capacity' : ''} enrolled${price > 0 ? ' · ${inr(price / 100)}' : ''}',
                  style: TextStyle(color: c.muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _statTile(RepwiseColorSet c, String label, String value, {bool warn = false}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.md)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: warn ? c.warn : c.ink)),
        ],
      ),
    );
  }
}
