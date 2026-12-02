import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../theme.dart';
import 'payroll_admin_repository.dart';

const _weekdayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Payroll rules: weekly off days, shift start time, late grace, paid leaves
/// per month. apps/api/src/routes/payroll.ts PATCH /payroll/settings.
class PayrollSettingsSheet extends StatefulWidget {
  const PayrollSettingsSheet({super.key});
  @override
  State<PayrollSettingsSheet> createState() => _PayrollSettingsSheetState();
}

class _PayrollSettingsSheetState extends State<PayrollSettingsSheet> {
  final _repo = const PayrollAdminRepository();
  Set<int> _weeklyOff = {};
  int _shiftHour = 9;
  int _shiftMinute = 0;
  int _lateGrace = 15;
  int _paidLeaves = 1;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await _repo.fetchSettings();
      setState(() {
        _weeklyOff = ((s['weeklyOffDays'] as List?) ?? []).map((e) => (e as num).toInt()).toSet();
        _shiftHour = (s['shiftStartHour'] as num?)?.toInt() ?? 9;
        _shiftMinute = (s['shiftStartMinute'] as num?)?.toInt() ?? 0;
        _lateGrace = (s['lateGraceMinutes'] as num?)?.toInt() ?? 15;
        _paidLeaves = (s['paidLeavesPerMonth'] as num?)?.toInt() ?? 1;
      });
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _repo.saveSettings({
        'weeklyOffDays': _weeklyOff.toList(),
        'shiftStartHour': _shiftHour,
        'shiftStartMinute': _shiftMinute,
        'lateGraceMinutes': _lateGrace,
        'paidLeavesPerMonth': _paidLeaves,
      });
      if (mounted) Navigator.of(context).pop();
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(left: 16, right: 16, top: 16, bottom: MediaQuery.of(context).viewInsets.bottom + 16),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Payroll settings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 14),
                    Text('Weekly off days', style: TextStyle(color: c.muted, fontSize: 13)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: List.generate(7, (i) {
                        final selected = _weeklyOff.contains(i);
                        return ChoiceChip(
                          label: Text(_weekdayLabels[i]),
                          selected: selected,
                          onSelected: (v) => setState(() => v ? _weeklyOff.add(i) : _weeklyOff.remove(i)),
                        );
                      }),
                    ),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(
                        child: TextFormField(
                          initialValue: '$_shiftHour',
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Shift start hour (0-23)'),
                          onChanged: (v) => _shiftHour = int.tryParse(v)?.clamp(0, 23) ?? _shiftHour,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          initialValue: '$_shiftMinute',
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Minute'),
                          onChanged: (v) => _shiftMinute = int.tryParse(v)?.clamp(0, 59) ?? _shiftMinute,
                        ),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    TextFormField(
                      initialValue: '$_lateGrace',
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Late grace period (minutes)'),
                      onChanged: (v) => _lateGrace = int.tryParse(v)?.clamp(0, 180) ?? _lateGrace,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      initialValue: '$_paidLeaves',
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Paid leaves per month'),
                      onChanged: (v) => _paidLeaves = int.tryParse(v)?.clamp(0, 31) ?? _paidLeaves,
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
      ),
    );
  }
}
