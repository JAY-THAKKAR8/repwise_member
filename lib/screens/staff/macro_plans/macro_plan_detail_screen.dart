import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../theme.dart';
import 'macro_plan_detail_cubit.dart';
import 'macro_plans_repository.dart';

class _MealItem {
  final _foodCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _calCtrl = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();
  final _fatCtrl = TextEditingController();

  _MealItem();
  _MealItem.from(Map<String, dynamic> m) {
    _foodCtrl.text = m['food']?.toString() ?? '';
    _qtyCtrl.text = m['qty']?.toString() ?? '';
    _calCtrl.text = (m['calories'] ?? 0).toString();
    _proteinCtrl.text = (m['protein'] ?? 0).toString();
    _carbsCtrl.text = (m['carbs'] ?? 0).toString();
    _fatCtrl.text = (m['fat'] ?? 0).toString();
  }

  Map<String, dynamic> toJson() => {
        'food': _foodCtrl.text.trim(),
        'qty': _qtyCtrl.text.trim(),
        'calories': num.tryParse(_calCtrl.text) ?? 0,
        'protein': num.tryParse(_proteinCtrl.text) ?? 0,
        'carbs': num.tryParse(_carbsCtrl.text) ?? 0,
        'fat': num.tryParse(_fatCtrl.text) ?? 0,
      };
}

class _Meal {
  final _nameCtrl = TextEditingController();
  final _timeCtrl = TextEditingController();
  final List<_MealItem> items = [];

  _Meal();
  _Meal.from(Map<String, dynamic> m) {
    _nameCtrl.text = m['name']?.toString() ?? '';
    _timeCtrl.text = m['time']?.toString() ?? '';
    for (final i in (m['items'] as List? ?? [])) {
      items.add(_MealItem.from((i as Map).cast<String, dynamic>()));
    }
  }

  Map<String, dynamic> toJson() => {'name': _nameCtrl.text.trim(), 'time': _timeCtrl.text.trim(), 'items': items.map((i) => i.toJson()).toList()};
}

/// A single macro plan: meta fields (title/goal/targets/notes) + a meal
/// builder (meals -> food items with calories/protein/carbs/fat). Create mode
/// (id == null) also offers "save as template" vs "assign directly to a
/// member" — mirrors web's /macro-plans/new + /macro-plans/[id].
class MacroPlanDetailScreen extends StatelessWidget {
  final String? id;
  final String memberId;
  final String memberName;
  final MacroPlansRepository repository;
  const MacroPlanDetailScreen({super.key, required this.id, this.memberId = '', this.memberName = '', this.repository = const MacroPlansRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) {
        final cubit = MacroPlanDetailCubit(repository, planId: id, prefilledMemberId: memberId, prefilledMemberName: memberName);
        if (id == null) {
          cubit.initCreate();
        } else {
          cubit.load();
        }
        return cubit;
      },
      child: _MacroPlanDetailView(isCreate: id == null, memberId: memberId),
    );
  }
}

class _MacroPlanDetailView extends StatefulWidget {
  final bool isCreate;
  final String memberId;
  const _MacroPlanDetailView({required this.isCreate, required this.memberId});
  @override
  State<_MacroPlanDetailView> createState() => _MacroPlanDetailViewState();
}

// All free-text controllers (title/goal targets/notes + the whole meal/food-item
// tree) live here, since they can't live cheaply in Equatable state — but every
// structural change (add/remove meal or item, save, status, delete, assign,
// goal, template-vs-member) goes through MacroPlanDetailCubit, and this class
// never calls setState.
class _MacroPlanDetailViewState extends State<_MacroPlanDetailView> {
  final _titleCtrl = TextEditingController();
  final _calorieCtrl = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final List<_Meal> _meals = [];
  List<dynamic>? _consumedInitialMeals;

  Map<String, dynamic> _bodyFromForm(String goal) => {
        'title': _titleCtrl.text.trim(),
        'goal': goal,
        'calorieTarget': num.tryParse(_calorieCtrl.text) ?? 0,
        'proteinTarget': num.tryParse(_proteinCtrl.text) ?? 0,
        'notes': _notesCtrl.text,
        'meals': _meals.where((m) => m._nameCtrl.text.trim().isNotEmpty).map((m) => m.toJson()).toList(),
      };

  // Runs once per freshly-loaded plan: seeds the meta fields and rebuilds the
  // local _meals tree from the cubit's raw JSON snapshot.
  void _consumeInitialMeals(MacroPlanDetailState state) {
    if (state.initialMeals == null || state.initialMeals == _consumedInitialMeals) return;
    _consumedInitialMeals = state.initialMeals;
    final plan = state.plan!;
    _titleCtrl.text = plan['title']?.toString() ?? '';
    _calorieCtrl.text = (plan['calorieTarget'] ?? 0).toString();
    _proteinCtrl.text = (plan['proteinTarget'] ?? 0).toString();
    _notesCtrl.text = plan['notes']?.toString() ?? '';
    _meals.clear();
    for (final m in state.initialMeals!) {
      _meals.add(_Meal.from((m as Map).cast<String, dynamic>()));
    }
    if (_meals.isEmpty) _meals.add(_Meal());
  }

  // Grows (never shrinks — removals mutate _meals/items directly before
  // calling the cubit) the local tree to match the cubit's counts.
  void _syncMeals(List<int> mealItemCounts) {
    while (_meals.length < mealItemCounts.length) {
      _meals.add(_Meal());
    }
    for (var i = 0; i < mealItemCounts.length && i < _meals.length; i++) {
      while (_meals[i].items.length < mealItemCounts[i]) {
        _meals[i].items.add(_MealItem());
      }
    }
  }

  Future<void> _save(BuildContext context, String goal) async {
    final cubit = context.read<MacroPlanDetailCubit>();
    await cubit.save(() => _bodyFromForm(goal));
    if (mounted && cubit.state.done) Navigator.of(context).pop(true);
  }

  Future<void> _delete(BuildContext context, Map<String, dynamic>? plan) async {
    final cubit = context.read<MacroPlanDetailCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${plan?['title'] ?? 'this template'}"?'),
        content: const Text('Plans already assigned to members are not affected.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await cubit.delete();
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _assignToMember(BuildContext context) async {
    final cubit = context.read<MacroPlanDetailCubit>();
    final member = await _pickMember(context, cubit);
    if (member == null) return;
    final error = await cubit.assign(member['_id'].toString(), member['name']?.toString() ?? '');
    if (!mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Assigned to ${member['name']}')));
      Navigator.of(context).pop(true);
    }
  }

  Future<Map<String, dynamic>?> _pickMember(BuildContext context, MacroPlanDetailCubit cubit) async {
    final searchCtrl = TextEditingController();
    List<dynamic> results = [];
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheetState) {
        return AlertDialog(
          title: const Text('Search member'),
          content: SizedBox(
            width: 320,
            height: 320,
            child: Column(
              children: [
                TextField(
                  controller: searchCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(hintText: 'Name, phone or code', prefixIcon: Icon(Icons.search)),
                  onChanged: (v) async {
                    if (v.trim().length < 2) return;
                    final r = await cubit.searchMembers(v);
                    setSheetState(() => results = r);
                  },
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView(
                    children: results.map((m) {
                      final mm = (m as Map).cast<String, dynamic>();
                      return ListTile(
                        title: Text(mm['name']?.toString() ?? ''),
                        subtitle: Text('${mm['code'] ?? ''} · ${mm['phone'] ?? ''}'),
                        onTap: () => Navigator.pop(ctx, mm),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel'))],
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<MacroPlanDetailCubit, MacroPlanDetailState>(
      builder: (context, state) {
        final cubit = context.read<MacroPlanDetailCubit>();
        _consumeInitialMeals(state);
        _syncMeals(state.mealItemCounts);
        final isTemplate = widget.isCreate ? state.asTemplate : state.plan?['isTemplate'] == true;
        return Scaffold(
          appBar: AppBar(
            title: Text(widget.isCreate ? 'New macro plan' : (state.plan?['title']?.toString() ?? 'Macro plan')),
            actions: widget.isCreate || state.loading
                ? null
                : [
                    if (isTemplate) IconButton(icon: const Icon(Icons.person_add_alt_outlined), tooltip: 'Assign to member', onPressed: () => _assignToMember(context)),
                    IconButton(icon: Icon(state.plan?['status'] == 'active' ? Icons.archive_outlined : Icons.unarchive_outlined), tooltip: 'Toggle status', onPressed: cubit.toggleStatus),
                    if (isTemplate) IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Delete', onPressed: () => _delete(context, state.plan)),
                  ],
          ),
          body: state.loading
              ? const Center(child: CircularProgressIndicator())
              : state.error != null && state.plan == null && !widget.isCreate
                  ? Center(child: Text(state.error!, style: TextStyle(color: c.danger)))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                      children: [
                        if (widget.isCreate && widget.memberId.isEmpty) ...[
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Save as reusable template'),
                            subtitle: const Text('Off = assign directly to a member'),
                            value: state.asTemplate,
                            onChanged: cubit.setAsTemplate,
                          ),
                          if (!state.asTemplate) ...[
                            const SizedBox(height: 8),
                            if (state.selectedMember == null)
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final m = await _pickMember(context, cubit);
                                  if (m != null) cubit.setSelectedMember(m);
                                },
                                icon: const Icon(Icons.search),
                                label: const Text('Search member'),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.md)),
                                child: Row(children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(state.selectedMember!['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                                        Text('${state.selectedMember!['code'] ?? ''} · ${state.selectedMember!['phone'] ?? ''}', style: TextStyle(color: c.muted, fontSize: 12)),
                                      ],
                                    ),
                                  ),
                                  TextButton(onPressed: cubit.clearSelectedMember, child: const Text('Change')),
                                ]),
                              ),
                          ],
                          const SizedBox(height: 12),
                        ],
                        TextField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: state.goal,
                          decoration: const InputDecoration(labelText: 'Goal'),
                          items: dietGoals.map((g) => DropdownMenuItem(value: g, child: Text(dietGoalLabels[g]!))).toList(),
                          onChanged: (v) => cubit.setGoal(v ?? state.goal),
                        ),
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(child: TextField(controller: _calorieCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Calorie target (kcal)'))),
                          const SizedBox(width: 10),
                          Expanded(child: TextField(controller: _proteinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Protein target (g)'))),
                        ]),
                        const SizedBox(height: 12),
                        TextField(controller: _notesCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Notes')),
                        const SizedBox(height: 20),
                        Row(children: [
                          const Expanded(child: Text('Meals', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                          TextButton.icon(onPressed: cubit.addMeal, icon: const Icon(Icons.add), label: const Text('Add meal')),
                        ]),
                        ..._meals.asMap().entries.map((e) => _mealCard(c, cubit, e.key, e.value)),
                        if (state.error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(state.error!, style: TextStyle(color: c.danger))),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: state.saving ? null : () => _save(context, state.goal),
                          child: state.saving
                              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : Text(widget.isCreate ? (state.asTemplate ? 'Save template' : 'Save and assign') : 'Save changes'),
                        ),
                      ],
                    ),
        );
      },
    );
  }

  Widget _mealCard(RepwiseColorSet c, MacroPlanDetailCubit cubit, int index, _Meal meal) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: TextField(controller: meal._nameCtrl, decoration: const InputDecoration(labelText: 'Meal name', isDense: true))),
            const SizedBox(width: 8),
            SizedBox(width: 90, child: TextField(controller: meal._timeCtrl, decoration: const InputDecoration(labelText: 'Time', isDense: true))),
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              onPressed: () {
                _meals.removeAt(index);
                cubit.removeMeal(index);
              },
            ),
          ]),
          ...meal.items.asMap().entries.map((e) => _itemRow(c, cubit, index, meal, e.key, e.value)),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(onPressed: () => cubit.addItem(index), icon: const Icon(Icons.add, size: 16), label: const Text('Add food item')),
          ),
        ],
      ),
    );
  }

  Widget _itemRow(RepwiseColorSet c, MacroPlanDetailCubit cubit, int mealIndex, _Meal meal, int index, _MealItem item) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        Expanded(flex: 3, child: TextField(controller: item._foodCtrl, decoration: const InputDecoration(labelText: 'Food', isDense: true))),
        const SizedBox(width: 6),
        Expanded(flex: 2, child: TextField(controller: item._qtyCtrl, decoration: const InputDecoration(labelText: 'Qty', isDense: true))),
        const SizedBox(width: 6),
        Expanded(flex: 2, child: TextField(controller: item._calCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Kcal', isDense: true))),
        IconButton(
          icon: const Icon(Icons.close, size: 16),
          onPressed: () {
            meal.items.removeAt(index);
            cubit.removeItem(mealIndex);
          },
        ),
      ]),
    );
  }
}
