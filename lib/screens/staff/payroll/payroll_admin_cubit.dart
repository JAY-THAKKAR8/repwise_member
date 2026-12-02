import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'my_payroll_cubit.dart' show currentPeriod;
import 'payroll_admin_repository.dart';

class PayrollAdminState extends Equatable {
  final String period;
  final String q;
  final Map<String, dynamic> summary;
  final int pendingRequests;
  final bool loading;
  final bool firstLoad;
  final bool generatingAll;
  final bool exporting;
  final String? error;
  final String? snackbarError;
  final String? toast;

  const PayrollAdminState({
    required this.period,
    this.q = '',
    this.summary = const {},
    this.pendingRequests = 0,
    this.loading = true,
    this.firstLoad = true,
    this.generatingAll = false,
    this.exporting = false,
    this.error,
    this.snackbarError,
    this.toast,
  });

  List<dynamic> get staff => (summary['staff'] as List?) ?? [];
  Map<String, dynamic> get totals => (summary['totals'] as Map?)?.cast<String, dynamic>() ?? {};

  List<dynamic> get filteredStaff {
    final needle = q.trim().toLowerCase();
    if (needle.isEmpty) return staff;
    return staff.where((s) {
      final m = (s as Map).cast<String, dynamic>();
      return (m['name']?.toString().toLowerCase().contains(needle) ?? false) || (m['staffNo']?.toString() ?? '').contains(needle);
    }).toList();
  }

  PayrollAdminState copyWith({
    String? period,
    String? q,
    Map<String, dynamic>? summary,
    int? pendingRequests,
    bool? loading,
    bool? firstLoad,
    bool? generatingAll,
    bool? exporting,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
    String? toast,
    bool clearToast = false,
  }) {
    return PayrollAdminState(
      period: period ?? this.period,
      q: q ?? this.q,
      summary: summary ?? this.summary,
      pendingRequests: pendingRequests ?? this.pendingRequests,
      loading: loading ?? this.loading,
      firstLoad: firstLoad ?? this.firstLoad,
      generatingAll: generatingAll ?? this.generatingAll,
      exporting: exporting ?? this.exporting,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
      toast: clearToast ? null : (toast ?? this.toast),
    );
  }

  @override
  List<Object?> get props => [period, q, summary, pendingRequests, loading, firstLoad, generatingAll, exporting, error, snackbarError, toast];
}

class PayrollAdminCubit extends SafeCubit<PayrollAdminState> {
  final PayrollAdminRepository _repo;
  PayrollAdminCubit(this._repo) : super(PayrollAdminState(period: currentPeriod()));

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final summary = await _repo.fetchSummary(state.period);
      // GET /punch-requests needs payroll.write, not just payroll.read — a
      // read-only user can view payroll fine but gets a 403 here, so this is
      // fetched separately and defaults to 0 rather than failing the whole load.
      var pendingRequests = 0;
      try {
        pendingRequests = (await _repo.fetchPunchRequests()).length;
      } on ApiError catch (_) {}
      emit(state.copyWith(summary: summary, pendingRequests: pendingRequests, loading: false, firstLoad: false));
    } on ApiError catch (e) {
      if (state.firstLoad) {
        emit(state.copyWith(error: e.message, loading: false, firstLoad: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false, firstLoad: false));
      }
    }
  }

  void setPeriod(String period) {
    if (period == state.period) return;
    emit(state.copyWith(period: period));
    load();
  }

  void setSearch(String q) => emit(state.copyWith(q: q));

  Future<void> generateAll() async {
    emit(state.copyWith(generatingAll: true));
    try {
      final created = await _repo.generateAll(state.period);
      emit(state.copyWith(toast: created > 0 ? 'Generated $created salary slip${created == 1 ? '' : 's'}' : 'Everyone with a base salary already has a slip'));
      await load();
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
    } finally {
      if (!isClosed) emit(state.copyWith(generatingAll: false));
    }
  }

  Future<List<int>?> exportXlsx() async {
    emit(state.copyWith(exporting: true));
    try {
      return await _repo.exportXlsx(state.period);
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
      return null;
    } finally {
      if (!isClosed) emit(state.copyWith(exporting: false));
    }
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
  void clearToast() => emit(state.copyWith(clearToast: true));
}
