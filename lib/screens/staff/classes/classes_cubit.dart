import 'package:equatable/equatable.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'classes_repository.dart';

class ClassesState extends Equatable {
  final List<dynamic> items;
  final bool loading;
  final bool firstLoad;
  final String? error;
  final String? snackbarError;

  const ClassesState({this.items = const [], this.loading = true, this.firstLoad = true, this.error, this.snackbarError});

  ClassesState copyWith({List<dynamic>? items, bool? loading, bool? firstLoad, String? error, bool clearError = false, String? snackbarError, bool clearSnackbarError = false}) {
    return ClassesState(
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

class ClassesCubit extends SafeCubit<ClassesState> {
  final ClassesRepository _repo;
  // Deliberately does NOT call load() here — see EquipmentCubit for why
  // (bloc_test's `wait` runs between act() and expect(), not before act()).
  ClassesCubit(this._repo) : super(const ClassesState());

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
