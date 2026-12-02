import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'audit_cubit.dart';
import 'audit_repository.dart';

/// Read-only audit trail (admin.ts /audit, audit.read perm). Bloc/Cubit-converted.
class AuditTab extends StatelessWidget {
  const AuditTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AuditCubit(const AuditRepository())..load(),
      child: const _AuditView(),
    );
  }
}

class _AuditView extends StatelessWidget {
  const _AuditView();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<AuditCubit, AuditState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<AuditCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<AuditCubit>();
        if (state.loading && state.firstLoad) return const Center(child: CircularProgressIndicator());
        if (state.error != null && state.firstLoad) return Center(child: Text(state.error!, style: TextStyle(color: c.danger)));
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: DateRangeButton(from: state.from, to: state.to, onChanged: (r) => cubit.setDateRange(r.from, r.to)),
              ),
            ),
            if (state.loading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: RefreshIndicator(
                onRefresh: cubit.load,
                child: ListView.builder(
                  itemCount: state.items.isEmpty ? 1 : state.items.length,
                  itemBuilder: (context, i) {
                    if (state.items.isEmpty) return const EmptyRow('No audit activity yet.');
                    final m = (state.items[i] as Map).cast<String, dynamic>();
                    return ListTile(
                      title: Text(m['summary']?.toString() ?? m['action']?.toString() ?? ''),
                      subtitle: Text('${m['actorName'] ?? ''} · ${formatDate(m['createdAt'] as String?)} ${formatTime(m['createdAt'] as String?)}'),
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
