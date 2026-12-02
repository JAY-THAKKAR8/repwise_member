import 'package:equatable/equatable.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import '../settings/gym_settings_repository.dart';
import '../staff_session.dart';
import 'invoices_repository.dart';

class InvoicesState extends Equatable {
  final List<dynamic> items;
  final Map<String, dynamic> statusCounts;
  final int total;
  final int page;
  final String status;
  final String q;
  final String? from;
  final String? to;
  final bool loading;
  final bool loadingMore;
  final bool firstLoad;
  final String? error;
  final String? snackbarError;
  // Gym name/UPI ID/GST flag — only used to build the per-row WhatsApp pay
  // reminder link, not shown as a settings form here.
  final Map<String, dynamic> gym;

  const InvoicesState({
    this.items = const [],
    this.statusCounts = const {},
    this.total = 0,
    this.page = 1,
    this.status = 'all',
    this.q = '',
    this.from,
    this.to,
    this.loading = true,
    this.loadingMore = false,
    this.firstLoad = true,
    this.error,
    this.snackbarError,
    this.gym = const {},
  });

  bool get hasMore => items.length < total;

  InvoicesState copyWith({
    List<dynamic>? items,
    Map<String, dynamic>? statusCounts,
    int? total,
    int? page,
    String? status,
    String? q,
    String? from,
    bool clearFrom = false,
    String? to,
    bool clearTo = false,
    bool? loading,
    bool? loadingMore,
    bool? firstLoad,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
    Map<String, dynamic>? gym,
  }) {
    return InvoicesState(
      items: items ?? this.items,
      statusCounts: statusCounts ?? this.statusCounts,
      total: total ?? this.total,
      page: page ?? this.page,
      status: status ?? this.status,
      q: q ?? this.q,
      from: clearFrom ? null : (from ?? this.from),
      to: clearTo ? null : (to ?? this.to),
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      firstLoad: firstLoad ?? this.firstLoad,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
      gym: gym ?? this.gym,
    );
  }

  @override
  List<Object?> get props => [items, statusCounts, total, page, status, q, from, to, loading, loadingMore, firstLoad, error, snackbarError, gym];
}

class InvoicesCubit extends SafeCubit<InvoicesState> {
  final InvoicesRepository _repo;
  final GymSettingsRepository _gymRepo = const GymSettingsRepository();
  InvoicesCubit(this._repo) : super(const InvoicesState()) {
    StaffSession.instance.selectedBranchId.addListener(load);
  }

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true, page: 1));
    try {
      final r = await _repo.fetchList(status: state.status, q: state.q, from: state.from, to: state.to, page: 1);
      final gym = state.gym.isEmpty ? await _gymRepo.fetchGym().catchError((_) => <String, dynamic>{}) : state.gym;
      emit(state.copyWith(
        items: (r['items'] as List?) ?? [],
        statusCounts: (r['statusCounts'] as Map?)?.cast<String, dynamic>() ?? {},
        total: (r['total'] as num?)?.toInt() ?? 0,
        loading: false,
        firstLoad: false,
        gym: gym,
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
      final nextPage = state.page + 1;
      final r = await _repo.fetchList(status: state.status, q: state.q, from: state.from, to: state.to, page: nextPage);
      emit(state.copyWith(items: [...state.items, ...((r['items'] as List?) ?? [])], page: nextPage, loadingMore: false));
    } on ApiError catch (_) {
      emit(state.copyWith(loadingMore: false));
    }
  }

  void setStatus(String status) {
    if (status == state.status) return;
    emit(state.copyWith(status: status));
    load();
  }

  void setSearch(String q) {
    if (q == state.q) return;
    emit(state.copyWith(q: q));
    load();
  }

  void setDateRange(String? from, String? to) {
    emit(state.copyWith(from: from, clearFrom: from == null, to: to, clearTo: to == null));
    load();
  }

  @override
  Future<void> close() {
    StaffSession.instance.selectedBranchId.removeListener(load);
    return super.close();
  }
}
