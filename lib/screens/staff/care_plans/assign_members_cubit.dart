import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import 'care_plans_repository.dart';

class AssignMembersState extends Equatable {
  final String search;
  final Map<String, Map<String, dynamic>> selected;
  final List<dynamic> results;
  final bool searching;
  final bool saving;
  final String? error;
  final bool done;

  const AssignMembersState({this.search = '', this.selected = const {}, this.results = const [], this.searching = false, this.saving = false, this.error, this.done = false});

  AssignMembersState copyWith({
    String? search,
    Map<String, Map<String, dynamic>>? selected,
    List<dynamic>? results,
    bool? searching,
    bool? saving,
    String? error,
    bool clearError = false,
    bool? done,
  }) {
    return AssignMembersState(
      search: search ?? this.search,
      selected: selected ?? this.selected,
      results: results ?? this.results,
      searching: searching ?? this.searching,
      saving: saving ?? this.saving,
      error: clearError ? null : (error ?? this.error),
      done: done ?? this.done,
    );
  }

  @override
  List<Object?> get props => [search, selected, results, searching, saving, error, done];
}

class AssignMembersCubit extends Cubit<AssignMembersState> {
  final CarePlansRepository _repo;
  final String planId;
  AssignMembersCubit(this._repo, this.planId, {required List<dynamic> initiallyAssigned})
      : super(AssignMembersState(selected: {for (final m in initiallyAssigned) (m as Map)['_id'].toString(): (m).cast<String, dynamic>()}));

  Future<void> search(String q) async {
    emit(state.copyWith(search: q, searching: true));
    try {
      final results = await _repo.searchMembers(q);
      emit(state.copyWith(results: results, searching: false));
    } on ApiError catch (_) {
      emit(state.copyWith(searching: false));
    }
  }

  void toggle(Map<String, dynamic> member) {
    final id = member['_id'].toString();
    final selected = {...state.selected};
    if (selected.containsKey(id)) {
      selected.remove(id);
    } else {
      selected[id] = member;
    }
    emit(state.copyWith(selected: selected));
  }

  Future<void> save() async {
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await _repo.assign(planId, state.selected.keys.toList());
      emit(state.copyWith(saving: false, done: true));
    } on ApiError catch (e) {
      emit(state.copyWith(saving: false, error: e.message));
    }
  }
}
