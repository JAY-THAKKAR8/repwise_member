import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../theme.dart';
import 'inventory_repository.dart';
import 'product_form_cubit.dart';

/// New/edit product — POST /inventory/products or PATCH /inventory/products/:id.
/// Mirrors web's ProductSheet (apps/web .../inventory/page.tsx).
class ProductFormScreen extends StatefulWidget {
  final Map<String, dynamic>? product; // null = new product
  final InventoryRepository repository;
  const ProductFormScreen({super.key, this.product, this.repository = const InventoryRepository()});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  late final _nameCtrl = TextEditingController(text: widget.product?['name']?.toString() ?? '');
  late final _categoryCtrl = TextEditingController(text: widget.product?['category']?.toString() ?? '');
  late final _skuCtrl = TextEditingController(text: widget.product?['sku']?.toString() ?? '');
  late final _costCtrl = TextEditingController(text: widget.product == null ? '' : _rupeeText(widget.product!['costPrice']));
  late final _sellCtrl = TextEditingController(text: widget.product == null ? '' : _rupeeText(widget.product!['sellPrice']));
  late final _lowStockCtrl = TextEditingController(text: widget.product?['lowStockThreshold']?.toString() ?? '0');

  String _rupeeText(dynamic paise) {
    final p = (paise as num?) ?? 0;
    return p == 0 ? '' : (p / 100).toString();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _categoryCtrl.dispose();
    _skuCtrl.dispose();
    _costCtrl.dispose();
    _sellCtrl.dispose();
    _lowStockCtrl.dispose();
    super.dispose();
  }

  Future<void> _save(BuildContext context) async {
    final cubit = context.read<ProductFormCubit>();
    await cubit.save(name: _nameCtrl.text, category: _categoryCtrl.text, sku: _skuCtrl.text, costText: _costCtrl.text, sellText: _sellCtrl.text, lowStockText: _lowStockCtrl.text);
    if (mounted && cubit.state.done) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.product != null;
    return BlocProvider(
      create: (_) => ProductFormCubit(widget.repository, productId: widget.product?['_id']?.toString()),
      child: BlocBuilder<ProductFormCubit, ProductFormState>(
        builder: (context, state) {
          final c = context.colors;
          return Scaffold(
            appBar: AppBar(title: Text(isEdit ? 'Edit ${widget.product?['name'] ?? ''}' : 'New product')),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Product name', hintText: 'e.g. Whey Protein 1kg')),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: TextField(controller: _categoryCtrl, decoration: const InputDecoration(labelText: 'Category', hintText: 'Supplements'))),
                    const SizedBox(width: 12),
                    Expanded(child: TextField(controller: _skuCtrl, decoration: const InputDecoration(labelText: 'SKU', hintText: 'Optional'))),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: TextField(controller: _costCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Cost price (₹)'))),
                    const SizedBox(width: 12),
                    Expanded(child: TextField(controller: _sellCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Sell price (₹)'))),
                  ]),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _lowStockCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Low-stock alert', hintText: 'Flag once stock falls to this or below. 0 = never.'),
                  ),
                  if (state.error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(state.error!, style: TextStyle(color: c.danger))),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: state.saving ? null : () => _save(context),
                    child: state.saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(isEdit ? 'Save changes' : 'Add product'),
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
