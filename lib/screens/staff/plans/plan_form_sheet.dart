import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import 'plans_screen.dart' show planColorSwatches;

/// Add/edit a membership or PT plan (POST/PATCH /plans).
class PlanFormSheet extends StatefulWidget {
  final Map<String, dynamic>? plan;
  const PlanFormSheet({super.key, this.plan});
  @override
  State<PlanFormSheet> createState() => _PlanFormSheetState();
}

class _PlanFormSheetState extends State<PlanFormSheet> {
  late final _nameCtrl = TextEditingController(text: widget.plan?['name']?.toString() ?? '');
  late final _priceCtrl = TextEditingController(text: widget.plan != null ? (((widget.plan!['price'] ?? 0) as num) / 100).toString() : '');
  late final _joiningFeeCtrl = TextEditingController(text: widget.plan != null ? (((widget.plan!['joiningFee'] ?? 0) as num) / 100).toString() : '0');
  late final _monthsCtrl = TextEditingController(text: (widget.plan?['months'] ?? 1).toString());
  late final _daysCtrl = TextEditingController(text: (widget.plan?['days'] ?? 0).toString());
  late final _sessionsCtrl = TextEditingController(text: (widget.plan?['sessions'] ?? 0).toString());
  late final _maxFreezeCtrl = TextEditingController(text: (widget.plan?['maxFreezeDays'] ?? 0).toString());
  late String _kind = widget.plan?['kind']?.toString() ?? 'membership';
  late String _color = widget.plan?['color']?.toString() ?? 'blue';
  late bool _active = widget.plan?['active'] != false;
  String? _error;
  bool _saving = false;

  bool get _isEdit => widget.plan != null;

  Future<void> _save() async {
    setState(() {
      _error = null;
      _saving = true;
    });
    final body = {
      'name': _nameCtrl.text.trim(),
      'kind': _kind,
      'months': _kind == 'pt' ? 0 : int.tryParse(_monthsCtrl.text) ?? 0,
      'days': _kind == 'pt' ? 0 : int.tryParse(_daysCtrl.text) ?? 0,
      'sessions': _kind == 'pt' ? int.tryParse(_sessionsCtrl.text) ?? 0 : 0,
      'price': ((double.tryParse(_priceCtrl.text) ?? 0) * 100).round(),
      'joiningFee': ((double.tryParse(_joiningFeeCtrl.text) ?? 0) * 100).round(),
      'maxFreezeDays': int.tryParse(_maxFreezeCtrl.text) ?? 0,
      'color': _color,
      'active': _active,
    };
    try {
      if (_isEdit) {
        await StaffApiClient.instance.patch('/plans/${widget.plan!['_id']}', body);
      } else {
        await StaffApiClient.instance.post('/plans', body);
      }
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
      appBar: AppBar(title: Text(_isEdit ? 'Edit plan' : 'New plan')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'membership', label: Text('Membership')), ButtonSegment(value: 'pt', label: Text('Personal training'))],
              selected: {_kind},
              onSelectionChanged: (s) => setState(() => _kind = s.first),
            ),
            const SizedBox(height: 16),
            TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Plan name')),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextField(controller: _priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price (₹)'))),
              const SizedBox(width: 12),
              Expanded(child: TextField(controller: _joiningFeeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Joining fee (₹)'))),
            ]),
            const SizedBox(height: 12),
            if (_kind == 'pt')
              TextField(controller: _sessionsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sessions'))
            else
              Row(children: [
                Expanded(child: TextField(controller: _monthsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Months'))),
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: _daysCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Days (if not months)'))),
              ]),
            const SizedBox(height: 12),
            TextField(controller: _maxFreezeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Max freeze days')),
            const SizedBox(height: 16),
            Text('Color', style: TextStyle(color: c.muted, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              children: planColorSwatches.entries.map((e) {
                final selected = _color == e.key;
                return GestureDetector(
                  onTap: () => setState(() => _color = e.key),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: e.value,
                      shape: BoxShape.circle,
                      border: Border.all(color: selected ? c.accent : c.line, width: selected ? 3 : 1),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('On sale'),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: c.danger))),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
