import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';

/// Gym name/address/GST fields — PATCH /settings (admin.ts), subset of a larger
/// shared endpoint also used by DeskRulesTab.
class GymSettingsTab extends StatefulWidget {
  const GymSettingsTab({super.key});
  @override
  State<GymSettingsTab> createState() => _GymSettingsTabState();
}

class _GymSettingsTabState extends State<GymSettingsTab> {
  Map<String, dynamic>? _gym;
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _gstinCtrl = TextEditingController();
  final _upiCtrl = TextEditingController();
  bool _gstRegistered = false;
  String? _error;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/settings');
      final gym = (r['gym'] as Map).cast<String, dynamic>();
      if (!mounted) return;
      setState(() {
        _gym = gym;
        _nameCtrl.text = gym['name']?.toString() ?? '';
        _addressCtrl.text = gym['address']?.toString() ?? '';
        _cityCtrl.text = gym['city']?.toString() ?? '';
        _phoneCtrl.text = gym['phone']?.toString() ?? '';
        _gstinCtrl.text = gym['gstin']?.toString() ?? '';
        _upiCtrl.text = gym['upiId']?.toString() ?? '';
        _gstRegistered = gym['gstRegistered'] == true;
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      await StaffApiClient.instance.patch('/settings', {
        'name': _nameCtrl.text.trim(),
        'address': _addressCtrl.text.trim(),
        'city': _cityCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'gstin': _gstinCtrl.text.trim(),
        'upiId': _upiCtrl.text.trim(),
        'gstRegistered': _gstRegistered,
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved')));
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_gym == null) return Center(child: Text(_error ?? 'Could not load', style: TextStyle(color: c.danger)));
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Gym name')),
          const SizedBox(height: 12),
          TextField(controller: _addressCtrl, decoration: const InputDecoration(labelText: 'Address')),
          const SizedBox(height: 12),
          TextField(controller: _cityCtrl, decoration: const InputDecoration(labelText: 'City')),
          const SizedBox(height: 12),
          TextField(controller: _phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
          const SizedBox(height: 12),
          TextField(controller: _upiCtrl, decoration: const InputDecoration(labelText: 'UPI ID')),
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('GST registered'),
            value: _gstRegistered,
            onChanged: (v) => setState(() => _gstRegistered = v),
          ),
          if (_gstRegistered) TextField(controller: _gstinCtrl, decoration: const InputDecoration(labelText: 'GSTIN')),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: c.danger))),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _saving ? null : _save,
            child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save'),
          ),
        ],
      ),
    );
  }
}
