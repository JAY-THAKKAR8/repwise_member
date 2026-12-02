import 'package:equatable/equatable.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'inventory_repository.dart';

class OrdersState extends Equatable {
  final List<dynamic> items;
  final int total;
  final int page;
  final int limit;
  final String kind;
  final bool loading;
  final bool firstLoad;
  final String? error;
  final String? snackbarError;

  const OrdersState({
    this.items = const [],
    this.total = 0,
    this.page = 1,
    this.limit = inventoryTxnPageSize,
    this.kind = '',
    this.loading = true,
    this.firstLoad = true,
    this.error,
    this.snackbarError,
  });

  OrdersState copyWith({
    List<dynamic>? items,
    int? total,
    int? page,
    int? limit,
    String? kind,
    bool? loading,
    bool? firstLoad,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
  }) {
    return OrdersState(
      items: items ?? this.items,
      total: total ?? this.total,
      page: page ?? this.page,
      limit: limit ?? this.limit,
      kind: kind ?? this.kind,
      loading: loading ?? this.loading,
      firstLoad: firstLoad ?? this.firstLoad,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
    );
  }

  @override
  List<Object?> get props => [items, total, page, limit, kind, loading, firstLoad, error, snackbarError];
}

class OrdersCubit extends SafeCubit<OrdersState> {
  final InventoryRepository _repo;
  OrdersCubit(this._repo) : super(const OrdersState());

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final r = await _repo.fetchTxns(kind: state.kind, page: state.page);
      emit(state.copyWith(items: r.items, total: r.total, page: r.page, limit: r.limit, loading: false, firstLoad: false));
    } on ApiError catch (e) {
      if (state.firstLoad) {
        emit(state.copyWith(error: e.message, loading: false, firstLoad: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false, firstLoad: false));
      }
    }
  }

  void setKind(String value) {
    if (value == state.kind) return;
    emit(state.copyWith(kind: value, page: 1));
    load();
  }

  void setPage(int value) {
    if (value == state.page || value < 1) return;
    emit(state.copyWith(page: value));
    load();
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
