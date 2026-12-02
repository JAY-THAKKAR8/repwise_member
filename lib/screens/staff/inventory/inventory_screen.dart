import 'package:flutter/material.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'orders_tab.dart';
import 'products_tab.dart';
import 'suppliers_tab.dart';

/// Gym shop — apps/api/src/routes/inventory.ts in full. Mirrors web's
/// Products/Orders/Suppliers tab layout at apps/web/.../inventory/page.tsx.
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});
  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  int _tab = 0;
  // Each tab owns its own BlocProvider, so any "add" action that needs the
  // tab's Cubit (e.g. Suppliers' "New supplier") must live inside that tab's
  // own widget tree, not in this Scaffold's AppBar — an AppBar action here is
  // a sibling of the IndexedStack, not a descendant of a tab's BlocProvider,
  // so context.read<TabCubit>() from here would throw ProviderNotFoundException.
  static const _tabs = [ProductsTab(), OrdersTab(), SuppliersTab()];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(title: const Text('Inventory')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: PillTabs(labels: const ['Products', 'Orders', 'Suppliers'], selected: _tab, onChanged: (i) => setState(() => _tab = i)),
            ),
          ),
          Text(
            'Supplements and merchandise your gym sells — stock, suppliers and a running order ledger.',
            style: TextStyle(color: c.muted, fontSize: 11.5),
          ),
          Expanded(child: IndexedStack(index: _tab, children: _tabs)),
        ],
      ),
    );
  }
}
