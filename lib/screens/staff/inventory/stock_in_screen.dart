import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../format.dart';
import '../../../theme.dart';
import 'inventory_repository.dart';
import 'stock_in_cubit.dart';

/// POST /inventory/stock-in — also recorded as a Supplies expense on the
/// backend automatically. Mirrors web's StockInSheet.
class StockInScreen extends StatefulWidget {
  final Map<String, dynamic> product;
  final InventoryRepository repository;
  const StockInScreen({super.key, required this.product, this.repository = const InventoryRepository()});

  @override
  State<StockInScreen> createState() => _StockInScreenState();
}

class _StockInScreenState extends State<StockInScreen> {
  final _qtyCtrl = TextEditingController(text: '1');
  late final _unitCostCtrl = TextEditingController(text: (((widget.product['costPrice'] as num?) ?? 0) / 100) == 0 ? '' : (((widget.product['costPrice'] as num?) ?? 0) / 100).toString());

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _unitCostCtrl.dispose();
    super.dispose();
  }

  Future<void> _save(BuildContext context) async {
    final cubit = context.read<StockInCubit>();
    await cubit.save(qtyText: _qtyCtrl.text, unitCostText: _unitCostCtrl.text);
    if (mounted && cubit.state.done) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => StockInCubit(widget.repository, productId: widget.product['_id'].toString())..loadSuppliers(),
      child: BlocBuilder<StockInCubit, StockInState>(
        builder: (context, state) {
          final c = context.colors;
          final qty = int.tryParse(_qtyCtrl.text) ?? 0;
          final unitCostPaise = ((double.tryParse(_unitCostCtrl.text) ?? 0) * 100).round();
          return Scaffold(
            appBar: AppBar(title: Text('Stock in — ${widget.product['name'] ?? ''}')),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Quantity received'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _unitCostCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Cost per unit (₹)'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  state.loadingSuppliers
                      ? const LinearProgressIndicator(minHeight: 2)
                      : DropdownButtonFormField<String>(
                          initialValue: state.supplierId.isEmpty ? '' : state.supplierId,
                          decoration: const InputDecoration(labelText: 'Supplier (optional)'),
                          items: [
                            const DropdownMenuItem(value: '', child: Text('—')),
                            ...state.suppliers.map((s) {
                              final m = (s as Map).cast<String, dynamic>();
                              return DropdownMenuItem(value: m['_id'].toString(), child: Text(m['name']?.toString() ?? ''));
                            }),
                          ],
                          onChanged: (v) => context.read<StockInCubit>().setSupplier(v ?? ''),
                        ),
                  const SizedBox(height: 12),
                  Text('Total paid: ${inr(qty * unitCostPaise / 100)} — recorded as a Supplies expense automatically.', style: TextStyle(color: c.muted, fontSize: 12.5)),
                  if (state.error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(state.error!, style: TextStyle(color: c.danger))),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: state.saving ? null : () => _save(context),
                    child: state.saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Add to stock'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
