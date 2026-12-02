import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../theme.dart';
import 'add_equipment_cubit.dart';
import 'add_equipment_repository.dart';
import 'equipment_screen.dart' show equipmentCategories, equipmentCategoryLabels;

/// New equipment form — mirrors the mockup: dashed "Add photo" box, asset tag,
/// purchase/warranty dates, and an Initial condition segmented control, with a
/// sticky Cancel/Save bottom bar.
class AddEquipmentScreen extends StatelessWidget {
  final AddEquipmentRepository repository;
  const AddEquipmentScreen({super.key, this.repository = const AddEquipmentRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AddEquipmentCubit(repository, initialCategory: equipmentCategories.first),
      child: const _AddEquipmentView(),
    );
  }
}

class _AddEquipmentView extends StatefulWidget {
  const _AddEquipmentView();
  @override
  State<_AddEquipmentView> createState() => _AddEquipmentViewState();
}

// Only manages TextEditingController lifecycle — never calls setState.
class _AddEquipmentViewState extends State<_AddEquipmentView> {
  final _nameCtrl = TextEditingController();
  final _assetTagCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  final _modelCtrl = TextEditingController();
  final _vendorCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _serviceDayCtrl = TextEditingController(text: '0');
  final _costCtrl = TextEditingController(text: '0');

  @override
  void dispose() {
    _nameCtrl.dispose();
    _assetTagCtrl.dispose();
    _brandCtrl.dispose();
    _modelCtrl.dispose();
    _vendorCtrl.dispose();
    _locationCtrl.dispose();
    _serviceDayCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  Future<void> _save(BuildContext context) async {
    final cubit = context.read<AddEquipmentCubit>();
    await cubit.save(
      name: _nameCtrl.text,
      assetTag: _assetTagCtrl.text,
      brand: _brandCtrl.text,
      model: _modelCtrl.text,
      vendor: _vendorCtrl.text,
      location: _locationCtrl.text,
      serviceDayText: _serviceDayCtrl.text,
      costText: _costCtrl.text,
    );
    if (mounted && cubit.state.done) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<AddEquipmentCubit, AddEquipmentState>(
      builder: (context, state) {
        final cubit = context.read<AddEquipmentCubit>();
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).pop(false)),
            title: const Text('Add equipment'),
          ),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: cubit.addPhoto,
                        child: state.photos.isEmpty
                            ? Container(
                                width: double.infinity,
                                height: 120,
                                decoration: BoxDecoration(border: Border.all(color: c.lineStrong, width: 1.5), borderRadius: BorderRadius.circular(RepwiseRadius.md)),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.camera_alt_outlined, color: c.accent, size: 28),
                                    const SizedBox(height: 8),
                                    Text('Add photo', style: TextStyle(color: c.accent, fontWeight: FontWeight.w700)),
                                  ],
                                ),
                              )
                            : SizedBox(
                                height: 90,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  children: [
                                    ...state.photos.map((p) => Padding(
                                          padding: const EdgeInsets.only(right: 8),
                                          child: Stack(children: [
                                            ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(base64Decode(p.split(',').last), width: 90, height: 90, fit: BoxFit.cover)),
                                            Positioned(
                                              right: 2,
                                              top: 2,
                                              child: GestureDetector(
                                                onTap: () => cubit.removePhoto(p),
                                                child: const CircleAvatar(radius: 10, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 12, color: Colors.white)),
                                              ),
                                            ),
                                          ]),
                                        )),
                                    if (state.photos.length < 6)
                                      Container(
                                        width: 90,
                                        height: 90,
                                        decoration: BoxDecoration(border: Border.all(color: c.line), borderRadius: BorderRadius.circular(8)),
                                        child: Icon(Icons.add_a_photo_outlined, color: c.muted),
                                      ),
                                  ],
                                ),
                              ),
                      ),
                      const SizedBox(height: 16),
                      TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Name', hintText: 'e.g. Treadmill 3')),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: state.category,
                            decoration: const InputDecoration(labelText: 'Category'),
                            items: equipmentCategories.map((e) => DropdownMenuItem(value: e, child: Text(equipmentCategoryLabels[e]!))).toList(),
                            onChanged: (v) => cubit.setCategory(v ?? state.category),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: TextField(controller: _assetTagCtrl, decoration: const InputDecoration(labelText: 'Asset tag', hintText: 'auto if blank'))),
                      ]),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(child: TextField(controller: _brandCtrl, decoration: const InputDecoration(labelText: 'Brand'))),
                        const SizedBox(width: 12),
                        Expanded(child: TextField(controller: _modelCtrl, decoration: const InputDecoration(labelText: 'Model'))),
                      ]),
                      const SizedBox(height: 12),
                      TextField(controller: _locationCtrl, decoration: const InputDecoration(labelText: 'Location', hintText: 'e.g. Cardio deck, 1st floor')),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(child: _dateField(context, c, 'Purchase date', state.purchaseDate, cubit.setPurchaseDate)),
                        const SizedBox(width: 12),
                        Expanded(child: TextField(controller: _costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Purchase cost (₹)'))),
                      ]),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(child: _dateField(context, c, 'Warranty end', state.warrantyEnd, cubit.setWarrantyEnd)),
                        const SizedBox(width: 12),
                        Expanded(child: TextField(controller: _serviceDayCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Service every (days)'))),
                      ]),
                      const SizedBox(height: 12),
                      TextField(controller: _vendorCtrl, decoration: const InputDecoration(labelText: 'Vendor')),
                      const SizedBox(height: 16),
                      Text('Initial condition', style: TextStyle(fontWeight: FontWeight.w700, color: c.ink)),
                      const SizedBox(height: 8),
                      SegmentedButton<String>(
                        segments: addEquipmentConditions.entries.map((e) => ButtonSegment(value: e.key, label: Text(e.value))).toList(),
                        selected: {state.condition},
                        onSelectionChanged: (s) => cubit.setCondition(s.first),
                      ),
                      if (state.error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(state.error!, style: TextStyle(color: c.danger))),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.line))),
                child: SafeArea(
                  top: false,
                  child: Row(children: [
                    Expanded(child: OutlinedButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel'))),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: state.saving ? null : () => _save(context),
                        child: state.saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save equipment'),
                      ),
                    ),
                  ]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _dateField(BuildContext context, RepwiseColorSet c, String label, DateTime? value, ValueChanged<DateTime> onPicked) {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(context: context, initialDate: value ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
        if (picked != null) onPicked(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Text(value != null ? '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}' : 'DD/MM/YYYY', style: TextStyle(color: value != null ? c.ink : c.muted)),
      ),
    );
  }
}
