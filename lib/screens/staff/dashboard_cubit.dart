import 'dart:async';

import 'package:equatable/equatable.dart';
import '../../core/api_error.dart';
import '../../core/safe_cubit.dart';
import 'billing/dues_repository.dart';
import 'dashboard_repository.dart';
import 'staff_session.dart';

const needsTabs = ['expiring', 'expired', 'dues', 'atRisk', 'leads'];

class DashboardState extends Equatable {
  final Map<String, dynamic>? data;
  final bool loading;
  final String? error;
  final String? snackbarError;
  // "Needs you today" sub-tab — mirrors web's NeedsYou component tabs.
  final String needsTab;
  final List<dynamic> duesItems;
  final List<dynamic> churnRisk;

  const DashboardState({this.data, this.loading = true, this.error, this.snackbarError, this.needsTab = 'expiring', this.duesItems = const [], this.churnRisk = const []});

  DashboardState copyWith({
    Map<String, dynamic>? data,
    bool? loading,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
    String? needsTab,
    List<dynamic>? duesItems,
    List<dynamic>? churnRisk,
  }) {
    return DashboardState(
      data: data ?? this.data,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
      needsTab: needsTab ?? this.needsTab,
      duesItems: duesItems ?? this.duesItems,
      churnRisk: churnRisk ?? this.churnRisk,
    );
  }

  @override
  List<Object?> get props => [data, loading, error, snackbarError, needsTab, duesItems, churnRisk];
}

class DashboardCubit extends SafeCubit<DashboardState> {
  final DashboardRepository _repo;
  final DuesRepository _duesRepo = const DuesRepository();
  Timer? _refreshTimer;
  DashboardCubit(this._repo) : super(const DashboardState()) {
    StaffSession.instance.selectedBranchId.addListener(load);
  }

  /// Mirrors web's `refetchInterval: 30_000` on the dashboard query. Started
  /// explicitly by the screen (not the constructor) so bloc_test timing is
  /// never raced by a background timer firing mid-test.
  void startAutoRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) => load());
  }

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final canCollect = StaffSession.instance.can('billing.collect');
      final data = await _repo.fetchDashboard();
      // Dashboard's own `dues` field is only a {total,count} summary — the
      // "Needs you today → Dues" tab needs the actual member list, which web
      // fetches as a second, always-on (not lazy) query when canCollect.
      final duesItems = canCollect ? await _duesRepo.fetchList(page: 1).then((r) => (r['items'] as List?) ?? []).catchError((_) => const <dynamic>[]) : const <dynamic>[];
      final churnRisk = await _repo.fetchChurnRisk().catchError((_) => const <dynamic>[]);
      emit(state.copyWith(data: data, duesItems: duesItems, churnRisk: churnRisk, loading: false));
    } on ApiError catch (e) {
      if (state.data == null) {
        emit(state.copyWith(error: e.message, loading: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false));
      }
    }
  }

  void setNeedsTab(String tab) => emit(state.copyWith(needsTab: tab));

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));

  @override
  Future<void> close() {
    _refreshTimer?.cancel();
    StaffSession.instance.selectedBranchId.removeListener(load);
    return super.close();
  }
}
