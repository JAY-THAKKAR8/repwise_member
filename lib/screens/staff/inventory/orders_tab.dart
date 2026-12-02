import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'inventory_repository.dart';
import 'orders_cubit.dart';

const _kindTone = {'purchase': BadgeTone.expiring, 'sale': BadgeTone.active, 'adjustment': BadgeTone.none};
const _kindLabel = {'purchase': 'Stock in', 'sale': 'Sale', 'adjustment': 'Adjustment'};

/// Order ledger — GET /inventory/txns. Mirrors web's OrdersTab.
class OrdersTab extends StatelessWidget {
  final InventoryRepository repository;
  const OrdersTab({super.key, this.repository = const InventoryRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => OrdersCubit(repository)..load(),
      child: const _OrdersView(),
    );
  }
}

class _OrdersView extends StatelessWidget {
  const _OrdersView();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<OrdersCubit, OrdersState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<OrdersCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<OrdersCubit>();
        if (state.loading && state.firstLoad) return const Center(child: CircularProgressIndicator());
        if (state.error != null && state.firstLoad) return Center(child: Text(state.error!, style: TextStyle(color: c.danger)));
        return RefreshIndicator(
          onRefresh: cubit.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: [
              Row(children: [
                Expanded(child: Text('${state.total} entries', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600))),
                DropdownButton<String>(
                  value: state.kind,
                  items: const [
                    DropdownMenuItem(value: '', child: Text('All')),
                    DropdownMenuItem(value: 'purchase', child: Text('Stock in')),
                    DropdownMenuItem(value: 'sale', child: Text('Sales')),
                  ],
                  onChanged: (v) => cubit.setKind(v ?? ''),
                ),
              ]),
              const SizedBox(height: 8),
              if (state.items.isEmpty) const EmptyRow('No orders yet.'),
              ...state.items.map((t) {
                final m = (t as Map).cast<String, dynamic>();
                final kind = m['kind']?.toString() ?? '';
                final profit = m['profit'];
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                  child: ListTile(
                    title: Text(m['productName']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${formatDate(m['createdAt'] as String?)} · Qty ${m['qty']}'),
                    trailing: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        StatusBadge(label: _kindLabel[kind] ?? kind, tone: _kindTone[kind] ?? BadgeTone.none),
                        const SizedBox(height: 4),
                        Text(inr(((m['amount'] ?? 0) as num) / 100), style: const TextStyle(fontWeight: FontWeight.w800)),
                        if (profit != null) Text('+${inr((profit as num) / 100)}', style: TextStyle(color: c.ok, fontSize: 11)),
                      ],
                    ),
                  ),
                );
              }),
              if (state.total > state.limit) ...[
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  TextButton(onPressed: state.page <= 1 ? null : () => cubit.setPage(state.page - 1), child: const Text('Previous')),
                  Text('Page ${state.page} of ${(state.total / state.limit).ceil()}'),
                  TextButton(onPressed: state.page * state.limit >= state.total ? null : () => cubit.setPage(state.page + 1), child: const Text('Next')),
                ]),
              ],
            ],
          ),
        );
      },
    );
  }
}
