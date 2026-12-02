import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'reports_repository.dart';

class ReportsState extends Equatable {
  final Map<String, dynamic>? data;
  final int rangeTab;
  final bool allBranches;
  final bool loading;
  final bool firstLoad;
  final String? error;
  final String? snackbarError;

  const ReportsState({this.data, this.rangeTab = 0, this.allBranches = false, this.loading = true, this.firstLoad = true, this.error, this.snackbarError});

  ReportsState copyWith({
    Map<String, dynamic>? data,
    int? rangeTab,
    bool? allBranches,
    bool? loading,
    bool? firstLoad,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
  }) {
    return ReportsState(
      data: data ?? this.data,
      rangeTab: rangeTab ?? this.rangeTab,
      allBranches: allBranches ?? this.allBranches,
      loading: loading ?? this.loading,
      firstLoad: firstLoad ?? this.firstLoad,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
    );
  }

  @override
  List<Object?> get props => [data, rangeTab, allBranches, loading, firstLoad, error, snackbarError];
}

class ReportsCubit extends SafeCubit<ReportsState> {
  final ReportsRepository _repo;
  ReportsCubit(this._repo) : super(const ReportsState());

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final days = reportsRangeOptions.values.elementAt(state.rangeTab);
      final data = await _repo.fetchReports(days, allBranches: state.allBranches);
      emit(state.copyWith(data: data, loading: false, firstLoad: false));
    } on ApiError catch (e) {
      if (state.firstLoad) {
        emit(state.copyWith(error: e.message, loading: false, firstLoad: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false, firstLoad: false));
      }
    }
  }

  void setRangeTab(int tab) {
    if (tab == state.rangeTab) return;
    emit(state.copyWith(rangeTab: tab));
    load();
  }

  void setAllBranches(bool value) {
    if (value == state.allBranches) return;
    emit(state.copyWith(allBranches: value));
    load();
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
