import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'macro_plans_repository.dart';

class MacroPlansState extends Equatable {
  final String scope; // 'templates' | 'assigned'
  final String q;
  final List<dynamic> items;
  final bool loading;
  final bool firstLoad;
  final String? error;
  final String? snackbarError;

  const MacroPlansState({this.scope = 'templates', this.q = '', this.items = const [], this.loading = true, this.firstLoad = true, this.error, this.snackbarError});

  MacroPlansState copyWith({
    String? scope,
    String? q,
    List<dynamic>? items,
    bool? loading,
    bool? firstLoad,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
  }) {
    return MacroPlansState(
      scope: scope ?? this.scope,
      q: q ?? this.q,
      items: items ?? this.items,
      loading: loading ?? this.loading,
      firstLoad: firstLoad ?? this.firstLoad,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
    );
  }

  @override
  List<Object?> get props => [scope, q, items, loading, firstLoad, error, snackbarError];
}

class MacroPlansCubit extends SafeCubit<MacroPlansState> {
  final MacroPlansRepository _repo;
  final String memberId;
  MacroPlansCubit(this._repo, {this.memberId = ''}) : super(MacroPlansState(scope: memberId.isNotEmpty ? 'assigned' : 'templates'));

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final items = await _repo.fetchList(scope: state.scope, memberId: memberId, q: state.q);
      emit(state.copyWith(items: items, loading: false, firstLoad: false));
    } on ApiError catch (e) {
      if (state.firstLoad) {
        emit(state.copyWith(error: e.message, loading: false, firstLoad: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false, firstLoad: false));
      }
    }
  }

  void setScope(String scope) {
    if (scope == state.scope) return;
    emit(state.copyWith(scope: scope));
    load();
  }

  void setSearch(String q) {
    if (q == state.q) return;
    emit(state.copyWith(q: q));
    load();
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
