import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../format.dart';
import '../../../theme.dart';
import 'inventory_repository.dart';
import 'sell_cubit.dart';

/// POST /inventory/sell — qty is checked against stock server-side. Member is
/// optional (blank = walk-in sale). Mirrors web's SellSheet.
class SellScreen extends StatefulWidget {
  final Map<String, dynamic> product;
  final InventoryRepository repository;
  const SellScreen({super.key, required this.product, this.repository = const InventoryRepository()});

  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen> {
  final _qtyCtrl = TextEditingController(text: '1');
  late final _unitPriceCtrl = TextEditingController(text: (((widget.product['sellPrice'] as num?) ?? 0) / 100).toString());
  final _memberSearchCtrl = TextEditingController();

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _unitPriceCtrl.dispose();
    _memberSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _save(BuildContext context) async {
    final cubit = context.read<SellCubit>();
    await cubit.save(qtyText: _qtyCtrl.text, unitPriceText: _unitPriceCtrl.text);
    if (mounted && cubit.state.done) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SellCubit(widget.repository, productId: widget.product['_id'].toString()),
      child: BlocBuilder<SellCubit, SellState>(
        builder: (context, state) {
          final c = context.colors;
          final cubit = context.read<SellCubit>();
          final qty = int.tryParse(_qtyCtrl.text) ?? 0;
          final unitPricePaise = ((double.tryParse(_unitPriceCtrl.text) ?? 0) * 100).round();
          return Scaffold(
            appBar: AppBar(title: Text('Sell — ${widget.product['name'] ?? ''}')),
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
                        decoration: const InputDecoration(labelText: 'Quantity'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _unitPriceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Price per unit (₹)'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: state.method,
                    decoration: const InputDecoration(labelText: 'Payment method'),
                    items: sellPaymentMethods.map((m) => DropdownMenuItem(value: m, child: Text(m.toUpperCase()))).toList(),
                    onChanged: (v) => cubit.setMethod(v ?? state.method),
                  ),
                  const SizedBox(height: 12),
                  Text('Member', style: TextStyle(fontWeight: FontWeight.w600, color: c.ink2, fontSize: 13)),
                  Text('Optional — leave blank for a walk-in sale.', style: TextStyle(color: c.muted, fontSize: 12)),
                  const SizedBox(height: 6),
                  if (state.member != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.sm), border: Border.all(color: c.line)),
                      child: Row(children: [
                        Expanded(child: Text('${state.member!['name'] ?? ''} · ${state.member!['code'] ?? ''}')),
                        TextButton(onPressed: cubit.clearMember, child: const Text('Change')),
                      ]),
                    )
                  else ...[
                    TextField(
                      controller: _memberSearchCtrl,
                      decoration: const InputDecoration(hintText: 'Search member by name, phone or code…', prefixIcon: Icon(Icons.search)),
                      onChanged: cubit.searchMembers,
                    ),
                    ...state.memberResults.map((r) {
                      final m = (r as Map).cast<String, dynamic>();
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(m['name']?.toString() ?? ''),
                        subtitle: Text('${m['code'] ?? ''} · ${m['phone'] ?? ''}'),
                        onTap: () {
                          cubit.pickMember(m);
                          _memberSearchCtrl.clear();
                        },
                      );
                    }),
                  ],
                  const SizedBox(height: 12),
                  Text('Total: ${inr(qty * unitPricePaise / 100)}', style: TextStyle(color: c.muted, fontSize: 12.5)),
                  if (state.error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(state.error!, style: TextStyle(color: c.danger))),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: state.saving ? null : () => _save(context),
                    child: state.saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Record sale'),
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
