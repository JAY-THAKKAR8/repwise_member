import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../theme.dart';
import 'plan_form_cubit.dart';
import 'plan_form_repository.dart';
import 'plans_screen.dart' show planColorSwatches;

/// Add/edit a membership or PT plan (POST/PATCH /plans).
class PlanFormSheet extends StatelessWidget {
  final Map<String, dynamic>? plan;
  final PlanFormRepository repository;
  const PlanFormSheet({super.key, this.plan, this.repository = const PlanFormRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PlanFormCubit(
        repository,
        planId: plan?['_id']?.toString(),
        kind: plan?['kind']?.toString() ?? 'membership',
        color: plan?['color']?.toString() ?? 'blue',
        active: plan?['active'] != false,
      ),
      child: _PlanFormView(plan: plan),
    );
  }
}

class _PlanFormView extends StatefulWidget {
  final Map<String, dynamic>? plan;
  const _PlanFormView({required this.plan});
  @override
  State<_PlanFormView> createState() => _PlanFormViewState();
}

// Only manages TextEditingController lifecycle — never calls setState.
class _PlanFormViewState extends State<_PlanFormView> {
  late final _nameCtrl = TextEditingController(text: widget.plan?['name']?.toString() ?? '');
  late final _priceCtrl = TextEditingController(text: widget.plan != null ? (((widget.plan!['price'] ?? 0) as num) / 100).toString() : '');
  late final _joiningFeeCtrl = TextEditingController(text: widget.plan != null ? (((widget.plan!['joiningFee'] ?? 0) as num) / 100).toString() : '0');
  late final _monthsCtrl = TextEditingController(text: (widget.plan?['months'] ?? 1).toString());
  late final _daysCtrl = TextEditingController(text: (widget.plan?['days'] ?? 0).toString());
  late final _sessionsCtrl = TextEditingController(text: (widget.plan?['sessions'] ?? 0).toString());
  late final _maxFreezeCtrl = TextEditingController(text: (widget.plan?['maxFreezeDays'] ?? 0).toString());

  bool get _isEdit => widget.plan != null;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _joiningFeeCtrl.dispose();
    _monthsCtrl.dispose();
    _daysCtrl.dispose();
    _sessionsCtrl.dispose();
    _maxFreezeCtrl.dispose();
    super.dispose();
  }

  Future<void> _save(BuildContext context) async {
    final cubit = context.read<PlanFormCubit>();
    await cubit.save(
      name: _nameCtrl.text,
      priceText: _priceCtrl.text,
      joiningFeeText: _joiningFeeCtrl.text,
      monthsText: _monthsCtrl.text,
      daysText: _daysCtrl.text,
      sessionsText: _sessionsCtrl.text,
      maxFreezeText: _maxFreezeCtrl.text,
    );
    if (mounted && cubit.state.done) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<PlanFormCubit, PlanFormState>(
      builder: (context, state) {
        final cubit = context.read<PlanFormCubit>();
        return Scaffold(
          appBar: AppBar(title: Text(_isEdit ? 'Edit plan' : 'New plan')),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedButton<String>(
                  segments: const [ButtonSegment(value: 'membership', label: Text('Membership')), ButtonSegment(value: 'pt', label: Text('Personal training'))],
                  selected: {state.kind},
                  onSelectionChanged: (s) => cubit.setKind(s.first),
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
                if (state.kind == 'pt')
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
                    final selected = state.color == e.key;
                    return GestureDetector(
                      onTap: () => cubit.setColor(e.key),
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
                  value: state.active,
                  onChanged: cubit.setActive,
                ),
                if (state.error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(state.error!, style: TextStyle(color: c.danger))),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: state.saving ? null : () => _save(context),
                  child: state.saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
