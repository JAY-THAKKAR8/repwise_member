import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'expenses_repository.dart';

DateTime expensesNow() => DateTime.now();
String isoOf(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class ExpensesState extends Equatable {
  final List<dynamic> items;
  final int total;
  final int count;
  final Map<String, dynamic> byCategory;
  final int? collected;
  final String from;
  final String to;
  final bool loading;
  final bool loadingMore;
  final bool firstLoad;
  final String? error;
  final String? snackbarError;

  ExpensesState({
    this.items = const [],
    this.total = 0,
    this.count = 0,
    this.byCategory = const {},
    this.collected,
    String? from,
    String? to,
    this.loading = true,
    this.loadingMore = false,
    this.firstLoad = true,
    this.error,
    this.snackbarError,
  })  : from = from ?? isoOf(DateTime(expensesNow().year, expensesNow().month, 1)),
        to = to ?? isoOf(expensesNow());

  bool get hasMore => items.length < count;

  ExpensesState copyWith({
    List<dynamic>? items,
    int? total,
    int? count,
    Map<String, dynamic>? byCategory,
    int? collected,
    bool clearCollected = false,
    String? from,
    String? to,
    bool? loading,
    bool? loadingMore,
    bool? firstLoad,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
  }) {
    return ExpensesState(
      items: items ?? this.items,
      total: total ?? this.total,
      count: count ?? this.count,
      byCategory: byCategory ?? this.byCategory,
      collected: clearCollected ? null : (collected ?? this.collected),
      from: from ?? this.from,
      to: to ?? this.to,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      firstLoad: firstLoad ?? this.firstLoad,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
    );
  }

  @override
  List<Object?> get props => [items, total, count, byCategory, collected, from, to, loading, loadingMore, firstLoad, error, snackbarError];
}

class ExpensesCubit extends SafeCubit<ExpensesState> {
  final ExpensesRepository _repo;
  ExpensesCubit(this._repo) : super(ExpensesState());

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final r = await _repo.fetchList(from: state.from, to: state.to, page: 1);
      final collected = await _repo.fetchCollectedThisMonth();
      emit(state.copyWith(
        items: (r['items'] as List?) ?? [],
        count: (r['count'] as num?)?.toInt() ?? 0,
        total: (r['total'] as num?)?.toInt() ?? 0,
        byCategory: (r['byCategory'] as Map?)?.cast<String, dynamic>() ?? {},
        collected: collected,
        clearCollected: collected == null,
        loading: false,
        firstLoad: false,
      ));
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
      final nextPage = (state.items.length ~/ expensesPageSize) + 1;
      final r = await _repo.fetchList(from: state.from, to: state.to, page: nextPage);
      emit(state.copyWith(items: [...state.items, ...((r['items'] as List?) ?? [])], loadingMore: false));
    } on ApiError catch (_) {
      emit(state.copyWith(loadingMore: false));
    }
  }

  void setDateRange(String from, String to) {
    emit(state.copyWith(from: from, to: to));
    load();
  }

  Future<void> voidExpense(String id, String reason) async {
    try {
      await _repo.voidExpense(id, reason);
      await load();
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
    }
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
