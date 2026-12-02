import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import 'macro_plans_repository.dart';

/// The screen keeps one TextEditingController tree per meal/food-item locally
/// (free text can't live in Equatable state cheaply) — this cubit drives
/// everything else: load/save, meal/item *counts* (so "Add meal"/"Add food
/// item"/remove work without the screen calling setState), goal, template
/// vs. direct-assign, and the picked member.
class MacroPlanDetailState extends Equatable {
  final bool loading;
  final bool saving;
  final String? error;
  final Map<String, dynamic>? plan;
  final List<dynamic>? initialMeals; // raw meals JSON from a loaded plan, consumed once by the screen
  final String goal;
  final bool asTemplate;
  final Map<String, dynamic>? selectedMember;
  final List<int> mealItemCounts; // one entry per meal, its food-item count
  final bool done;

  const MacroPlanDetailState({
    this.loading = true,
    this.saving = false,
    this.error,
    this.plan,
    this.initialMeals,
    this.goal = 'general',
    this.asTemplate = true,
    this.selectedMember,
    this.mealItemCounts = const [],
    this.done = false,
  });

  MacroPlanDetailState copyWith({
    bool? loading,
    bool? saving,
    String? error,
    bool clearError = false,
    Map<String, dynamic>? plan,
    List<dynamic>? initialMeals,
    String? goal,
    bool? asTemplate,
    Map<String, dynamic>? selectedMember,
    bool clearSelectedMember = false,
    List<int>? mealItemCounts,
    bool? done,
  }) {
    return MacroPlanDetailState(
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      error: clearError ? null : (error ?? this.error),
      plan: plan ?? this.plan,
      initialMeals: initialMeals ?? this.initialMeals,
      goal: goal ?? this.goal,
      asTemplate: asTemplate ?? this.asTemplate,
      selectedMember: clearSelectedMember ? null : (selectedMember ?? this.selectedMember),
      mealItemCounts: mealItemCounts ?? this.mealItemCounts,
      done: done ?? this.done,
    );
  }

  @override
  List<Object?> get props => [loading, saving, error, plan, initialMeals, goal, asTemplate, selectedMember, mealItemCounts, done];
}

class MacroPlanDetailCubit extends Cubit<MacroPlanDetailState> {
  final MacroPlansRepository _repo;
  final String? planId;
  MacroPlanDetailCubit(this._repo, {this.planId, String? prefilledMemberId, String? prefilledMemberName})
      : super(MacroPlanDetailState(
          asTemplate: prefilledMemberId == null || prefilledMemberId.isEmpty,
          selectedMember: (prefilledMemberId != null && prefilledMemberId.isNotEmpty) ? {'_id': prefilledMemberId, 'name': prefilledMemberName ?? '', 'code': '', 'phone': ''} : null,
        ));

  void initCreate() => emit(state.copyWith(loading: false, mealItemCounts: const [0]));

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final plan = await _repo.fetchOne(planId!);
      final meals = (plan['meals'] as List?) ?? [];
      emit(state.copyWith(
        loading: false,
        plan: plan,
        initialMeals: meals,
        goal: plan['goal']?.toString() ?? 'general',
        mealItemCounts: meals.isEmpty ? [0] : meals.map((m) => (((m as Map)['items'] as List?) ?? []).length).toList(),
      ));
    } on ApiError catch (e) {
      emit(state.copyWith(loading: false, error: e.message));
    }
  }

  void setGoal(String v) => emit(state.copyWith(goal: v));
  void setAsTemplate(bool v) => emit(state.copyWith(asTemplate: v));
  void setSelectedMember(Map<String, dynamic> m) => emit(state.copyWith(selectedMember: m));
  void clearSelectedMember() => emit(state.copyWith(clearSelectedMember: true));

  void addMeal() => emit(state.copyWith(mealItemCounts: [...state.mealItemCounts, 0]));
  void removeMeal(int index) => emit(state.copyWith(mealItemCounts: [...state.mealItemCounts]..removeAt(index)));
  void addItem(int mealIndex) {
    final counts = [...state.mealItemCounts];
    counts[mealIndex]++;
    emit(state.copyWith(mealItemCounts: counts));
  }

  void removeItem(int mealIndex) {
    final counts = [...state.mealItemCounts];
    counts[mealIndex]--;
    emit(state.copyWith(mealItemCounts: counts));
  }

  Future<void> save(Map<String, dynamic> Function() bodyFromForm) async {
    emit(state.copyWith(saving: true, clearError: true));
    try {
      if (planId == null) {
        final body = bodyFromForm();
        if (!state.asTemplate) {
          if (state.selectedMember == null) {
            emit(state.copyWith(saving: false, error: 'Pick a member first.'));
            return;
          }
          body['memberId'] = state.selectedMember!['_id'];
        }
        await _repo.create(body);
      } else {
        await _repo.update(planId!, bodyFromForm());
      }
      emit(state.copyWith(saving: false, done: true));
    } on ApiError catch (e) {
      emit(state.copyWith(saving: false, error: e.message));
    }
  }

  Future<void> toggleStatus() async {
    final next = state.plan!['status'] == 'active' ? 'archived' : 'active';
    try {
      final plan = await _repo.update(planId!, {'status': next});
      emit(state.copyWith(plan: plan));
    } on ApiError catch (e) {
      emit(state.copyWith(error: e.message));
    }
  }

  Future<bool> delete() async {
    try {
      await _repo.delete(planId!);
      return true;
    } on ApiError catch (e) {
      emit(state.copyWith(error: e.message));
      return false;
    }
  }

  Future<String?> assign(String memberId, String memberName) async {
    try {
      await _repo.assign(planId!, memberId);
      return null;
    } on ApiError catch (e) {
      return e.message;
    }
  }

  Future<List<dynamic>> searchMembers(String q) => _repo.searchMembers(q);
}
