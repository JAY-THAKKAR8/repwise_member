import 'package:equatable/equatable.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'inventory_repository.dart';

class SuppliersState extends Equatable {
  final List<dynamic> items;
  final bool loading;
  final bool firstLoad;
  final String? error;
  final String? snackbarError;

  const SuppliersState({this.items = const [], this.loading = true, this.firstLoad = true, this.error, this.snackbarError});

  SuppliersState copyWith({List<dynamic>? items, bool? loading, bool? firstLoad, String? error, bool clearError = false, String? snackbarError, bool clearSnackbarError = false}) {
    return SuppliersState(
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

class SuppliersCubit extends SafeCubit<SuppliersState> {
  final InventoryRepository _repo;
  SuppliersCubit(this._repo) : super(const SuppliersState());

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final items = await _repo.fetchSuppliers();
      emit(state.copyWith(items: items, loading: false, firstLoad: false));
    } on ApiError catch (e) {
      if (state.firstLoad) {
        emit(state.copyWith(error: e.message, loading: false, firstLoad: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false, firstLoad: false));
      }
    }
  }

  Future<bool> add({required String name, required String phone, required String notes}) async {
    if (name.trim().length < 2) {
      emit(state.copyWith(snackbarError: 'Enter the supplier name'));
      return false;
    }
    try {
      await _repo.createSupplier({'name': name.trim(), 'phone': phone.trim(), 'notes': notes.trim()});
      await load();
      return true;
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
      return false;
    }
  }

  Future<void> remove(String id) async {
    try {
      await _repo.deleteSupplier(id);
      await load();
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
    }
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
