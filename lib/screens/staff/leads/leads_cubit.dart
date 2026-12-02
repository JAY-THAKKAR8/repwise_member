import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'leads_repository.dart';

class LeadsState extends Equatable {
  final List<dynamic> items;
  final List<dynamic> referrals;
  final String filter; // narrow-view stage filter, UI-only concern
  final String q;
  final String? from;
  final String? to;
  final bool loading;
  final bool firstLoad;
  final String? error;
  final String? snackbarError;

  const LeadsState({
    this.items = const [],
    this.referrals = const [],
    this.filter = 'new',
    this.q = '',
    this.from,
    this.to,
    this.loading = true,
    this.firstLoad = true,
    this.error,
    this.snackbarError,
  });

  LeadsState copyWith({
    List<dynamic>? items,
    List<dynamic>? referrals,
    String? filter,
    String? q,
    String? from,
    bool clearFrom = false,
    String? to,
    bool clearTo = false,
    bool? loading,
    bool? firstLoad,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
  }) {
    return LeadsState(
      items: items ?? this.items,
      referrals: referrals ?? this.referrals,
      filter: filter ?? this.filter,
      q: q ?? this.q,
      from: clearFrom ? null : (from ?? this.from),
      to: clearTo ? null : (to ?? this.to),
      loading: loading ?? this.loading,
      firstLoad: firstLoad ?? this.firstLoad,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
    );
  }

  @override
  List<Object?> get props => [items, referrals, filter, q, from, to, loading, firstLoad, error, snackbarError];
}

class LeadsCubit extends SafeCubit<LeadsState> {
  final LeadsRepository _repo;
  LeadsCubit(this._repo) : super(const LeadsState());

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final items = await _repo.fetchList(q: state.q, from: state.from, to: state.to);
      final referrals = await _repo.fetchReferrals();
      emit(state.copyWith(items: items, referrals: referrals, loading: false, firstLoad: false));
    } on ApiError catch (e) {
      if (state.firstLoad) {
        emit(state.copyWith(error: e.message, loading: false, firstLoad: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false, firstLoad: false));
      }
    }
  }

  void setFilter(String filter) => emit(state.copyWith(filter: filter));

  void setSearch(String q) {
    if (q == state.q) return;
    emit(state.copyWith(q: q));
    load();
  }

  void setDateRange(String? from, String? to) {
    emit(state.copyWith(from: from, clearFrom: from == null, to: to, clearTo: to == null));
    load();
  }

  /// Optimistic stage move with rollback — builds new list/map instances
  /// rather than mutating in place, so Equatable-based state comparison
  /// actually sees the change (and so a failed PATCH can cleanly restore the
  /// exact previous value).
  Future<void> moveStage(String leadId, String stage) async {
    final idx = state.items.indexWhere((l) => (l as Map)['_id'].toString() == leadId);
    if (idx == -1) return;
    final prevStage = (state.items[idx] as Map)['stage'];
    final optimistic = [...state.items];
    optimistic[idx] = {...(optimistic[idx] as Map), 'stage': stage};
    emit(state.copyWith(items: optimistic));
    try {
      await _repo.updateStage(leadId, stage);
    } on ApiError catch (e) {
      final reverted = [...state.items];
      final revertIdx = reverted.indexWhere((l) => (l as Map)['_id'].toString() == leadId);
      if (revertIdx != -1) reverted[revertIdx] = {...(reverted[revertIdx] as Map), 'stage': prevStage};
      emit(state.copyWith(items: reverted, snackbarError: e.message));
    }
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
