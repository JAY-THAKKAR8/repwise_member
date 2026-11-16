import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import 'equipment_screen.dart' show equipmentCategories, equipmentCategoryLabels;

const _conditions = {'good': 'Good', 'fair': 'Needs service', 'needs_attention': 'Broken'};

/// New equipment form — mirrors the mockup: dashed "Add photo" box, asset tag,
/// purchase/warranty dates, and an Initial condition segmented control, with a
/// sticky Cancel/Save bottom bar. Photos are picked+resized by image_picker
/// itself (maxWidth/maxHeight), then base64-encoded for GridFS storage.
class AddEquipmentScreen extends StatefulWidget {
  const AddEquipmentScreen({super.key});
  @override
  State<AddEquipmentScreen> createState() => _AddEquipmentScreenState();
}

class _AddEquipmentScreenState extends State<AddEquipmentScreen> {
  final _nameCtrl = TextEditingController();
  final _assetTagCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  final _modelCtrl = TextEditingController();
  final _vendorCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _serviceDayCtrl = TextEditingController(text: '0');
  final _costCtrl = TextEditingController(text: '0');
  String _category = equipmentCategories.first;
  String _condition = 'good';
  DateTime? _purchaseDate;
  DateTime? _warrantyEnd;
  final List<String> _photos = [];
  String? _error;
  bool _saving = false;

  Future<void> _addPhoto() async {
    if (_photos.length >= 6) return;
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 480, maxHeight: 480, imageQuality: 70);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() => _photos.add('data:image/jpeg;base64,${base64Encode(bytes)}'));
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Enter the equipment name');
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      await StaffApiClient.instance.post('/equipment', {
        'name': _nameCtrl.text.trim(),
        'category': _category,
        'assetTag': _assetTagCtrl.text.trim(),
        'brand': _brandCtrl.text.trim(),
        'model': _modelCtrl.text.trim(),
        'vendor': _vendorCtrl.text.trim(),
        'location': _locationCtrl.text.trim(),
        'serviceDayOfMonth': int.tryParse(_serviceDayCtrl.text) ?? 0,
        'purchaseCost': ((double.tryParse(_costCtrl.text) ?? 0) * 100).round(),
        'purchaseDate': _purchaseDate != null ? _purchaseDate!.toIso8601String().substring(0, 10) : '',
        'warrantyEndDate': _warrantyEnd != null ? _warrantyEnd!.toIso8601String().substring(0, 10) : '',
        'condition': _condition,
        'photos': _photos,
      });
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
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
                    onTap: _addPhoto,
                    child: _photos.isEmpty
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
                                ..._photos.map((p) => Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: Stack(children: [
                                        ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(base64Decode(p.split(',').last), width: 90, height: 90, fit: BoxFit.cover)),
                                        Positioned(
                                          right: 2,
                                          top: 2,
                                          child: GestureDetector(
                                            onTap: () => setState(() => _photos.remove(p)),
                                            child: const CircleAvatar(radius: 10, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 12, color: Colors.white)),
                                          ),
                                        ),
                                      ]),
                                    )),
                                if (_photos.length < 6)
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
                        initialValue: _category,
                        decoration: const InputDecoration(labelText: 'Category'),
                        items: equipmentCategories.map((e) => DropdownMenuItem(value: e, child: Text(equipmentCategoryLabels[e]!))).toList(),
                        onChanged: (v) => setState(() => _category = v ?? _category),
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
                    Expanded(child: _dateField(c, 'Purchase date', _purchaseDate, (d) => setState(() => _purchaseDate = d))),
                    const SizedBox(width: 12),
                    Expanded(child: TextField(controller: _costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Purchase cost (₹)'))),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _dateField(c, 'Warranty end', _warrantyEnd, (d) => setState(() => _warrantyEnd = d))),
                    const SizedBox(width: 12),
                    Expanded(child: TextField(controller: _serviceDayCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Service every (days)'))),
                  ]),
                  const SizedBox(height: 12),
                  TextField(controller: _vendorCtrl, decoration: const InputDecoration(labelText: 'Vendor')),
                  const SizedBox(height: 16),
                  Text('Initial condition', style: TextStyle(fontWeight: FontWeight.w700, color: c.ink)),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: _conditions.entries.map((e) => ButtonSegment(value: e.key, label: Text(e.value))).toList(),
                    selected: {_condition},
                    onSelectionChanged: (s) => setState(() => _condition = s.first),
                  ),
                  if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: c.danger))),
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
                    onPressed: _saving ? null : _save,
                    child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save equipment'),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateField(RepwiseColorSet c, String label, DateTime? value, ValueChanged<DateTime> onPicked) {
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
