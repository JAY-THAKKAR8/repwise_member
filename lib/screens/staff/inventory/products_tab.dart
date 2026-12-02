import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import '../staff_session.dart';
import 'inventory_repository.dart';
import 'product_form_screen.dart';
import 'products_cubit.dart';
import 'sell_screen.dart';
import 'stock_in_screen.dart';

class ProductsTab extends StatelessWidget {
  final InventoryRepository repository;
  const ProductsTab({super.key, this.repository = const InventoryRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProductsCubit(repository)..load(),
      child: const _ProductsView(),
    );
  }
}

class _ProductsView extends StatelessWidget {
  const _ProductsView();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final canWrite = StaffSession.instance.can('inventory.write');
    return BlocConsumer<ProductsCubit, ProductsState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<ProductsCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<ProductsCubit>();
        if (state.loading && state.firstLoad) return const Center(child: CircularProgressIndicator());
        if (state.error != null && state.firstLoad) return Center(child: Text(state.error!, style: TextStyle(color: c.danger)));
        return RefreshIndicator(
          onRefresh: cubit.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
            children: [
              if (canWrite)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('New product'),
                      onPressed: () async {
                        final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const ProductFormScreen()));
                        if (changed == true) cubit.load();
                      },
                    ),
                  ),
                ),
              TextField(decoration: const InputDecoration(hintText: 'Search product or SKU…', prefixIcon: Icon(Icons.search), isDense: true), onChanged: cubit.setSearch),
              const SizedBox(height: 10),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: const Text('All'), selected: state.category.isEmpty, onSelected: (_) => cubit.setCategory(''))),
                    ...state.categories.map((cat) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(label: Text(cat.toString()), selected: state.category == cat, onSelected: (_) => cubit.setCategory(cat.toString())),
                        )),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(label: const Text('Low stock'), selected: state.lowStockOnly, onSelected: cubit.setLowStockOnly),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (state.items.isEmpty) const EmptyRow('No products yet.'),
              ...state.items.map((p) {
                final m = (p as Map).cast<String, dynamic>();
                final threshold = ((m['lowStockThreshold'] ?? 0) as num).toInt();
                final stockQty = ((m['stockQty'] ?? 0) as num).toInt();
                final low = threshold > 0 && stockQty <= threshold;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                                Text(
                                  '${(m['category'] ?? '').toString().isEmpty ? 'Uncategorised' : m['category']}${(m['sku'] ?? '').toString().isNotEmpty ? ' · ${m['sku']}' : ''}',
                                  style: TextStyle(color: c.muted, fontSize: 12.5),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(inr(((m['sellPrice'] ?? 0) as num) / 100), style: const TextStyle(fontWeight: FontWeight.w800)),
                              Text('cost ${inr(((m['costPrice'] ?? 0) as num) / 100)}', style: TextStyle(color: c.muted, fontSize: 11)),
                            ],
                          ),
                        ]),
                        const SizedBox(height: 8),
                        Row(children: [
                          Text('Stock: $stockQty', style: TextStyle(fontWeight: FontWeight.w700, color: low ? c.danger : c.ink)),
                          if (low) ...[const SizedBox(width: 6), const StatusBadge(label: 'Low', tone: BadgeTone.due)],
                        ]),
                        if (canWrite) ...[
                          const SizedBox(height: 8),
                          Row(children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.local_shipping_outlined, size: 15),
                                label: const Text('Stock in'),
                                onPressed: () async {
                                  final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => StockInScreen(product: m)));
                                  if (changed == true) cubit.load();
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton.icon(
                                icon: const Icon(Icons.shopping_cart_outlined, size: 15),
                                label: const Text('Sell'),
                                onPressed: stockQty == 0
                                    ? null
                                    : () async {
                                        final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => SellScreen(product: m)));
                                        if (changed == true) cubit.load();
                                      },
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: () async {
                                final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ProductFormScreen(product: m)));
                                if (changed == true) cubit.load();
                              },
                              child: const Text('Edit'),
                            ),
                          ]),
                        ],
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }
}
