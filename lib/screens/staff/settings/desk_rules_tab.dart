import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';

/// Front-desk behavior toggles + kiosk exit PIN — PATCH /settings (same endpoint
/// as GymSettingsTab, different field subset).
class DeskRulesTab extends StatefulWidget {
  const DeskRulesTab({super.key});
  @override
  State<DeskRulesTab> createState() => _DeskRulesTabState();
}

class _DeskRulesTabState extends State<DeskRulesTab> {
  Map<String, dynamic>? _gym;
  bool _blockOnDues = false;
  bool _qrCheckin = false;
  bool _kioskShowDues = false;
  final _checkinsPerDayCtrl = TextEditingController(text: '0');
  final _discountCtrl = TextEditingController(text: '0');
  final _kioskPinCtrl = TextEditingController();
  bool _kioskPinSet = false;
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
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/settings');
      final gym = (r['gym'] as Map).cast<String, dynamic>();
      if (!mounted) return;
      setState(() {
        _gym = gym;
        _blockOnDues = gym['blockOnDues'] == true;
        _qrCheckin = gym['qrCheckin'] == true;
        _kioskShowDues = gym['kioskShowDuesAmount'] == true;
        _checkinsPerDayCtrl.text = (gym['checkinsPerDay'] ?? 0).toString();
        _discountCtrl.text = (gym['frontDeskMaxDiscountPct'] ?? 0).toString();
        _kioskPinSet = gym['kioskPinSet'] == true;
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save({Map<String, dynamic>? extra}) async {
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      await StaffApiClient.instance.patch('/settings', {
        'blockOnDues': _blockOnDues,
        'qrCheckin': _qrCheckin,
        'kioskShowDuesAmount': _kioskShowDues,
        'checkinsPerDay': int.tryParse(_checkinsPerDayCtrl.text) ?? 0,
        'frontDeskMaxDiscountPct': double.tryParse(_discountCtrl.text) ?? 0,
        ...?extra,
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved')));
      _kioskPinCtrl.clear();
      _load();
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading && _gym == null) return const Center(child: CircularProgressIndicator());
    if (_gym == null) return Center(child: Text(_error ?? 'Could not load', style: TextStyle(color: c.danger)));
    return Column(
      children: [
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Block check-in when dues are owed'), value: _blockOnDues, onChanged: (v) => setState(() => _blockOnDues = v)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Allow phone/QR check-in'), value: _qrCheckin, onChanged: (v) => setState(() => _qrCheckin = v)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Show dues amount on kiosk'), value: _kioskShowDues, onChanged: (v) => setState(() => _kioskShowDues = v)),
          const SizedBox(height: 8),
          TextField(controller: _checkinsPerDayCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Check-ins allowed per day (0 = unlimited)')),
          const SizedBox(height: 12),
          TextField(controller: _discountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Front-desk max discount %')),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: c.danger))),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: _saving ? null : () => _save(), child: const Text('Save')),
          const Divider(height: 32),
          Text('Kiosk exit PIN', style: Theme.of(context).textTheme.titleMedium),
          Text(_kioskPinSet ? 'A PIN is set — staff need it to exit kiosk mode.' : 'No PIN set — anyone can exit kiosk mode.', style: TextStyle(color: c.muted)),
          const SizedBox(height: 8),
          TextField(controller: _kioskPinCtrl, keyboardType: TextInputType.number, maxLength: 4, decoration: const InputDecoration(labelText: 'New 4-digit PIN (blank to clear)', counterText: '')),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _saving ? null : () => _save(extra: {'kioskPin': _kioskPinCtrl.text.trim()}),
            child: Text(_kioskPinCtrl.text.trim().isEmpty ? 'Clear PIN' : 'Set PIN'),
          ),
        ],
      ),
          ),
        ),
      ],
    );
  }
}
