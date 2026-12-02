import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'add_expense_sheet.dart';
import 'expenses_cubit.dart';
import 'expenses_repository.dart';

const expenseCategories = ['rent', 'salary', 'utilities', 'equipment', 'marketing', 'maintenance', 'supplies', 'other'];
String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Expenses — mirrors the mockup: a custom date-range picker, a dark "TOTAL
/// SPENT" hero (with a vs-collected/net line when the server's insights
/// endpoint is reachable), category spend bars, and an infinite-scroll
/// "Recent" list with icon chips. Backed by expenses.ts (list/add/void, never
/// hard-deleted). Bloc/Cubit-converted.
class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ExpensesCubit(const ExpensesRepository())..load(),
      child: const _ExpensesView(),
    );
  }
}

class _ExpensesView extends StatefulWidget {
  const _ExpensesView();
  @override
  State<_ExpensesView> createState() => _ExpensesViewState();
}

class _ExpensesViewState extends State<_ExpensesView> {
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
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) context.read<ExpensesCubit>().loadMore();
  }

  Future<void> _void(BuildContext context, Map<String, dynamic> expense) async {
    final cubit = context.read<ExpensesCubit>();
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Void expense'),
        content: TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, reasonCtrl.text.trim()), child: const Text('Void')),
        ],
      ),
    );
    if (reason == null || reason.length < 3) return;
    cubit.voidExpense(expense['_id'].toString(), reason);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<ExpensesCubit, ExpensesState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<ExpensesCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<ExpensesCubit>();
        if (state.loading && state.firstLoad) return const Center(child: CircularProgressIndicator());
        if (state.error != null && state.firstLoad) return Center(child: Text(state.error!, style: TextStyle(color: c.danger)));
        final topCategories = state.byCategory.entries.toList()..sort((a, b) => (b.value as num).compareTo(a.value as num));
        final maxCat = topCategories.isEmpty ? 1 : (topCategories.first.value as num);
        final net = state.collected != null ? state.collected! - state.total : null;
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'expenses-fab',
            backgroundColor: RepwiseColors.lime,
            foregroundColor: RepwiseColors.plum,
            onPressed: () async {
              final added = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const AddExpenseSheet()));
              if (added == true) cubit.load();
            },
            icon: const Icon(Icons.add),
            label: const Text('Add expense', style: TextStyle(fontWeight: FontWeight.w800)),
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
                      Row(
                        children: [
                          const Expanded(child: Text('Expenses', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900))),
                          DateRangeButton(
                            from: state.from,
                            to: state.to,
                            allowAll: false,
                            onChanged: (r) => cubit.setDateRange(r.from ?? state.from, r.to ?? state.to),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      GradientHeroCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('TOTAL SPENT · ${formatDate(state.from)} – ${formatDate(state.to)}', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 0.5)),
                            const SizedBox(height: 8),
                            Text(inr(state.total / 100), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
                            if (state.collected != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text('vs ${inr(state.collected! / 100)} collected · net ${inr((net ?? 0) / 100)}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (topCategories.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                          child: Column(
                            children: topCategories.map((e) {
                              final frac = (e.value as num) / maxCat;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Expanded(child: Text(_cap(e.key), style: const TextStyle(fontWeight: FontWeight.w700))),
                                      Text(inr((e.value as num) / 100), style: const TextStyle(fontWeight: FontWeight.w700)),
                                    ]),
                                    const SizedBox(height: 6),
                                    ClipRRect(borderRadius: BorderRadius.circular(999), child: LinearProgressIndicator(value: frac.toDouble(), minHeight: 8, backgroundColor: c.surface2, valueColor: AlwaysStoppedAnimation(c.accent))),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      const SizedBox(height: 20),
                      Row(children: [
                        const Expanded(child: Text('Recent', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                        Text('${state.items.length} of ${state.count}', style: TextStyle(color: c.muted)),
                      ]),
                      const SizedBox(height: 8),
                      if (state.items.isEmpty) const EmptyRow('No expenses this month.'),
                      ...state.items.map((e) {
                        final m = (e as Map).cast<String, dynamic>();
                        final voided = m['voided'] == true;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                          child: ListTile(
                            leading: Container(width: 40, height: 40, decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(RepwiseRadius.sm)), child: Icon(Icons.account_balance_wallet_outlined, color: c.accent, size: 18)),
                            title: Text((m['description'] ?? '').toString().isEmpty ? _cap(m['category']?.toString() ?? '') : m['description'].toString(), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, decoration: voided ? TextDecoration.lineThrough : null)),
                            subtitle: Text('${_cap(m['category']?.toString() ?? '')} · ${m['vendor'] ?? ''} · ${formatDate(m['date'] as String?)}', style: const TextStyle(fontSize: 13)),
                            trailing: Text(inr(((m['amount'] ?? 0) as num) / 100), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: voided ? c.muted : c.ink)),
                            onLongPress: voided ? null : () => _void(context, m),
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
}
