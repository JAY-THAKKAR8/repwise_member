import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../theme.dart';
import 'gym_settings_cubit.dart';
import 'gym_settings_repository.dart';

/// Front-desk behavior toggles + kiosk exit PIN — PATCH /settings (same endpoint
/// and same Cubit as GymSettingsTab, different field subset). Load/save
/// Bloc/Cubit-converted; field controllers stay in the View.
class DeskRulesTab extends StatelessWidget {
  const DeskRulesTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => GymSettingsCubit(const GymSettingsRepository())..load(),
      child: const _DeskRulesView(),
    );
  }
}

class _DeskRulesView extends StatefulWidget {
  const _DeskRulesView();
  @override
  State<_DeskRulesView> createState() => _DeskRulesViewState();
}

class _DeskRulesViewState extends State<_DeskRulesView> {
  bool _blockOnDues = false;
  bool _qrCheckin = false;
  bool _kioskShowDues = false;
  final _checkinsPerDayCtrl = TextEditingController(text: '0');
  final _discountCtrl = TextEditingController(text: '0');
  final _kioskPinCtrl = TextEditingController();
  bool _kioskPinSet = false;
  bool _initialized = false;

  void _initFromGym(Map<String, dynamic> gym) {
    if (_initialized) return;
    _initialized = true;
    _blockOnDues = gym['blockOnDues'] == true;
    _qrCheckin = gym['qrCheckin'] == true;
    _kioskShowDues = gym['kioskShowDuesAmount'] == true;
    _checkinsPerDayCtrl.text = (gym['checkinsPerDay'] ?? 0).toString();
    _discountCtrl.text = (gym['frontDeskMaxDiscountPct'] ?? 0).toString();
    _kioskPinSet = gym['kioskPinSet'] == true;
  }

  Future<void> _save(BuildContext context, {Map<String, dynamic>? extra}) async {
    final cubit = context.read<GymSettingsCubit>();
    final ok = await cubit.save({
      'blockOnDues': _blockOnDues,
      'qrCheckin': _qrCheckin,
      'kioskShowDuesAmount': _kioskShowDues,
      'checkinsPerDay': int.tryParse(_checkinsPerDayCtrl.text) ?? 0,
      'frontDeskMaxDiscountPct': double.tryParse(_discountCtrl.text) ?? 0,
      ...?extra,
    });
    if (ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved')));
      _kioskPinCtrl.clear();
      _initialized = false;
      cubit.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<GymSettingsCubit, GymSettingsState>(
      builder: (context, state) {
        if (state.loading && state.gym == null) return const Center(child: CircularProgressIndicator());
        if (state.gym == null) return Center(child: Text(state.error ?? 'Could not load', style: TextStyle(color: c.danger)));
        _initFromGym(state.gym!);
        return Column(
          children: [
            if (state.loading) const LinearProgressIndicator(minHeight: 2),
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
                    if (state.error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(state.error!, style: TextStyle(color: c.danger))),
                    const SizedBox(height: 16),
                    ElevatedButton(onPressed: state.saving ? null : () => _save(context), child: const Text('Save')),
                    const Divider(height: 32),
                    Text('Kiosk exit PIN', style: Theme.of(context).textTheme.titleMedium),
                    Text(_kioskPinSet ? 'A PIN is set — staff need it to exit kiosk mode.' : 'No PIN set — anyone can exit kiosk mode.', style: TextStyle(color: c.muted)),
                    const SizedBox(height: 8),
                    TextField(controller: _kioskPinCtrl, keyboardType: TextInputType.number, maxLength: 4, decoration: const InputDecoration(labelText: 'New 4-digit PIN (blank to clear)', counterText: '')),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: state.saving ? null : () => _save(context, extra: {'kioskPin': _kioskPinCtrl.text.trim()}),
                      child: Text(_kioskPinCtrl.text.trim().isEmpty ? 'Clear PIN' : 'Set PIN'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
