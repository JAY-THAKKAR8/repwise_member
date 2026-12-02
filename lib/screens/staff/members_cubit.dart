import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/api_error.dart';
import '../../core/safe_cubit.dart';
import 'members_repository.dart';
import 'staff_session.dart';

class MembersState extends Equatable {
  final List<dynamic> items;
  final Map<String, dynamic> counts;
  final int total;
  final String q;
  final String status;
  final String sort;
  final String? joinFrom;
  final String? joinTo;
  final bool loading;
  final bool loadingMore;
  final bool firstLoad;
  final String? error;
  final String? snackbarError;
  final bool selecting;
  final Set<String> selected;
  final String? toast;

  const MembersState({
    this.items = const [],
    this.counts = const {},
    this.total = 0,
    this.q = '',
    this.status = 'all',
    this.sort = 'recent',
    this.joinFrom,
    this.joinTo,
    this.loading = true,
    this.loadingMore = false,
    this.firstLoad = true,
    this.error,
    this.snackbarError,
    this.selecting = false,
    this.selected = const {},
    this.toast,
  });

  bool get hasMore => items.length < total;

  MembersState copyWith({
    List<dynamic>? items,
    Map<String, dynamic>? counts,
    int? total,
    String? q,
    String? status,
    String? sort,
    String? joinFrom,
    bool clearJoinFrom = false,
    String? joinTo,
    bool clearJoinTo = false,
    bool? loading,
    bool? loadingMore,
    bool? firstLoad,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
    bool? selecting,
    Set<String>? selected,
    String? toast,
    bool clearToast = false,
  }) {
    return MembersState(
      items: items ?? this.items,
      counts: counts ?? this.counts,
      total: total ?? this.total,
      q: q ?? this.q,
      status: status ?? this.status,
      sort: sort ?? this.sort,
      joinFrom: clearJoinFrom ? null : (joinFrom ?? this.joinFrom),
      joinTo: clearJoinTo ? null : (joinTo ?? this.joinTo),
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      firstLoad: firstLoad ?? this.firstLoad,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
      selecting: selecting ?? this.selecting,
      selected: selected ?? this.selected,
      toast: clearToast ? null : (toast ?? this.toast),
    );
  }

  @override
  List<Object?> get props => [items, counts, total, q, status, sort, joinFrom, joinTo, loading, loadingMore, firstLoad, error, snackbarError, selecting, selected, toast];
}

class MembersCubit extends SafeCubit<MembersState> {
  final MembersRepository _repo;
  MembersCubit(this._repo) : super(const MembersState()) {
    StaffSession.instance.selectedBranchId.addListener(load);
  }

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final r = await _repo.fetchList(q: state.q, status: state.status, sort: state.sort, from: state.joinFrom, to: state.joinTo, page: 1);
      emit(state.copyWith(
        items: (r['items'] as List?) ?? [],
        counts: (r['counts'] as Map?)?.cast<String, dynamic>() ?? {},
        total: (r['total'] as num?)?.toInt() ?? 0,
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
      final nextPage = (state.items.length ~/ membersPageSize) + 1;
      final r = await _repo.fetchList(q: state.q, status: state.status, sort: state.sort, from: state.joinFrom, to: state.joinTo, page: nextPage);
      emit(state.copyWith(items: [...state.items, ...((r['items'] as List?) ?? [])], loadingMore: false));
    } on ApiError catch (_) {
      emit(state.copyWith(loadingMore: false));
    }
  }

  void setSearch(String q) {
    if (q == state.q) return;
    emit(state.copyWith(q: q));
    load();
  }

  void setStatus(String status) {
    if (status == state.status) return;
    emit(state.copyWith(status: status));
    load();
  }

  void setSort(String sort) {
    if (sort == state.sort) return;
    emit(state.copyWith(sort: sort));
    load();
  }

  void setJoinRange(String? from, String? to) {
    emit(state.copyWith(joinFrom: from, clearJoinFrom: from == null, joinTo: to, clearJoinTo: to == null));
    load();
  }

  void toggleSelecting() => emit(state.copyWith(selecting: !state.selecting, selected: {}));

  void toggleSelected(String id) {
    final next = {...state.selected};
    next.contains(id) ? next.remove(id) : next.add(id);
    emit(state.copyWith(selected: next));
  }

  Future<bool> bulkArchive(bool archived, String reason) async {
    try {
      await _repo.archiveBulk(state.selected.toList(), archived, reason);
      emit(state.copyWith(selecting: false, selected: {}));
      await load();
      return true;
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
      return false;
    }
  }

  Future<bool> bulkDelete(String reason) async {
    try {
      final deleted = await _repo.deleteBulk(state.selected.toList(), reason);
      emit(state.copyWith(selecting: false, selected: {}, toast: 'Deleted $deleted member(s).'));
      await load();
      return true;
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
      return false;
    }
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
  void clearToast() => emit(state.copyWith(clearToast: true));

  @override
  Future<void> close() {
    StaffSession.instance.selectedBranchId.removeListener(load);
    return super.close();
  }
}
