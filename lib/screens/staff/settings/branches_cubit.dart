import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'branches_repository.dart';

class BranchesState extends Equatable {
  final List<dynamic> items;
  final bool loading;
  final bool firstLoad;
  final String? error;
  final String? snackbarError;

  const BranchesState({this.items = const [], this.loading = true, this.firstLoad = true, this.error, this.snackbarError});

  BranchesState copyWith({List<dynamic>? items, bool? loading, bool? firstLoad, String? error, bool clearError = false, String? snackbarError, bool clearSnackbarError = false}) {
    return BranchesState(
      items: items ?? this.items,
      loading: loading ?? this.loading,
      firstLoad: firstLoad ?? this.firstLoad,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
    );
  }

  @override
  List<Object?> get props => [items, loading, firstLoad, error, snackbarError];
}

class BranchesCubit extends SafeCubit<BranchesState> {
  final BranchesRepository _repo;
  BranchesCubit(this._repo) : super(const BranchesState());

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

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
