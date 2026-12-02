import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'plans_repository.dart';

class PlansState extends Equatable {
  final List<dynamic> items;
  final int tab;
  final bool loading;
  final bool firstLoad;
  final String? error;
  final String? snackbarError;

  const PlansState({this.items = const [], this.tab = 0, this.loading = true, this.firstLoad = true, this.error, this.snackbarError});

  PlansState copyWith({List<dynamic>? items, int? tab, bool? loading, bool? firstLoad, String? error, bool clearError = false, String? snackbarError, bool clearSnackbarError = false}) {
    return PlansState(
      items: items ?? this.items,
      tab: tab ?? this.tab,
      loading: loading ?? this.loading,
      firstLoad: firstLoad ?? this.firstLoad,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
    );
  }

  @override
  List<Object?> get props => [items, tab, loading, firstLoad, error, snackbarError];
}

class PlansCubit extends SafeCubit<PlansState> {
  final PlansRepository _repo;
  PlansCubit(this._repo) : super(const PlansState());

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final items = await _repo.fetchList();
      emit(state.copyWith(items: items, loading: false, firstLoad: false));
    } on ApiError catch (e) {
      if (state.firstLoad) {
        emit(state.copyWith(error: e.message, loading: false, firstLoad: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false, firstLoad: false));
      }
    }
  }

  void setTab(int tab) => emit(state.copyWith(tab: tab));

  Future<bool> delete(String id) async {
    try {
      await _repo.delete(id);
      await load();
      return true;
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
      return false;
    }
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
