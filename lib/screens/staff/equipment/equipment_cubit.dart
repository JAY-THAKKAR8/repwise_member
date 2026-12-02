import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'equipment_repository.dart';

const equipmentPageSize = 20;

class EquipmentState extends Equatable {
  final List<dynamic> items;
  final Map<String, dynamic> summary;
  final int total;
  final String category;
  final String status;
  final String search;
  final bool loading;
  final bool loadingMore;
  // True only until the first request finishes (success or fail) — gates the
  // full-page spinner/error. _items.isEmpty alone isn't safe for that: a
  // filter with zero real results also looks "empty" and would wrongly
  // re-trigger the full-page block on every later switch to it.
  final bool firstLoad;
  final String? error;
  // A non-blocking error from a later (non-first) load — the screen shows
  // this as a SnackBar via BlocListener, then the cubit clears it so it
  // doesn't re-fire on an unrelated rebuild.
  final String? snackbarError;

  const EquipmentState({
    this.items = const [],
    this.summary = const {},
    this.total = 0,
    this.category = '',
    this.status = 'all',
    this.search = '',
    this.loading = true,
    this.loadingMore = false,
    this.firstLoad = true,
    this.error,
    this.snackbarError,
  });

  bool get hasMore => items.length < total;

  EquipmentState copyWith({
    List<dynamic>? items,
    Map<String, dynamic>? summary,
    int? total,
    String? category,
    String? status,
    String? search,
    bool? loading,
    bool? loadingMore,
    bool? firstLoad,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
  }) {
    return EquipmentState(
      items: items ?? this.items,
      summary: summary ?? this.summary,
      total: total ?? this.total,
      category: category ?? this.category,
      status: status ?? this.status,
      search: search ?? this.search,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      firstLoad: firstLoad ?? this.firstLoad,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
    );
  }

  @override
  List<Object?> get props => [items, summary, total, category, status, search, loading, loadingMore, firstLoad, error, snackbarError];
}

class EquipmentCubit extends SafeCubit<EquipmentState> {
  final EquipmentRepository _repo;
  // Deliberately does NOT call load() here — a constructor firing an
  // un-awaited async side effect makes every test race against it (bloc_test's
  // `wait` runs between act() and expect(), not before act()). The call site
  // triggers the first load explicitly instead (see EquipmentScreen).
  EquipmentCubit(this._repo) : super(const EquipmentState());

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final r = await _repo.fetchList(category: state.category, status: state.status, search: state.search, page: 1, limit: equipmentPageSize);
      final summary = await _repo.fetchSummary();
      emit(state.copyWith(items: r.items, total: r.total, summary: summary, loading: false, firstLoad: false));
    } on ApiError catch (e) {
      if (state.firstLoad) {
        emit(state.copyWith(error: e.message, loading: false, firstLoad: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false, firstLoad: false));
      }
    }
  }

  Future<void> loadMore() async {
    if (state.loadingMore || state.loading || !state.hasMore) return;
    emit(state.copyWith(loadingMore: true));
    try {
      final nextPage = (state.items.length ~/ equipmentPageSize) + 1;
      final r = await _repo.fetchList(category: state.category, status: state.status, search: state.search, page: nextPage, limit: equipmentPageSize);
      emit(state.copyWith(items: [...state.items, ...r.items], loadingMore: false));
    } on ApiError catch (_) {
      emit(state.copyWith(loadingMore: false));
    }
  }

  void setCategory(String value) {
    if (value == state.category) return;
    emit(state.copyWith(category: value));
    load();
  }

  void setStatus(String value) {
    if (value == state.status) return;
    emit(state.copyWith(status: value));
    load();
  }

  void setSearch(String value) {
    if (value == state.search) return;
    emit(state.copyWith(search: value));
    load();
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
