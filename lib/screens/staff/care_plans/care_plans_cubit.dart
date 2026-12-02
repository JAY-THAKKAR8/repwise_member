import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'care_plans_repository.dart';

class CarePlansState extends Equatable {
  final List<dynamic> items;
  final bool loading;
  final bool firstLoad;
  final String? error;
  final String? snackbarError;

  const CarePlansState({this.items = const [], this.loading = true, this.firstLoad = true, this.error, this.snackbarError});

  CarePlansState copyWith({List<dynamic>? items, bool? loading, bool? firstLoad, String? error, bool clearError = false, String? snackbarError, bool clearSnackbarError = false}) {
    return CarePlansState(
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

class CarePlansCubit extends SafeCubit<CarePlansState> {
  final CarePlansRepository _repo;
  final String kind;
  CarePlansCubit(this._repo, this.kind) : super(const CarePlansState());

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final items = await _repo.fetchList(kind);
      emit(state.copyWith(items: items, loading: false, firstLoad: false));
    } on ApiError catch (e) {
      if (state.firstLoad) {
        emit(state.copyWith(error: e.message, loading: false, firstLoad: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false, firstLoad: false));
      }
    }
  }

  Future<bool> create(String name) async {
    try {
      await _repo.create(kind, name, '');
      await load();
      return true;
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
      return false;
    }
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
