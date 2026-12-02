import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'audit_repository.dart';

class AuditState extends Equatable {
  final List<dynamic> items;
  final String? from;
  final String? to;
  final bool loading;
  final bool firstLoad;
  final String? error;
  final String? snackbarError;

  const AuditState({this.items = const [], this.from, this.to, this.loading = true, this.firstLoad = true, this.error, this.snackbarError});

  AuditState copyWith({
    List<dynamic>? items,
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
    return AuditState(
      items: items ?? this.items,
      from: clearFrom ? null : (from ?? this.from),
      to: clearTo ? null : (to ?? this.to),
      loading: loading ?? this.loading,
      firstLoad: firstLoad ?? this.firstLoad,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
    );
  }

  @override
  List<Object?> get props => [items, from, to, loading, firstLoad, error, snackbarError];
}

class AuditCubit extends SafeCubit<AuditState> {
  final AuditRepository _repo;
  AuditCubit(this._repo) : super(const AuditState());

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final items = await _repo.fetchList(from: state.from, to: state.to);
      emit(state.copyWith(items: items, loading: false, firstLoad: false));
    } on ApiError catch (e) {
      if (state.firstLoad) {
        emit(state.copyWith(error: e.message, loading: false, firstLoad: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false, firstLoad: false));
      }
    }
  }

  void setDateRange(String? from, String? to) {
    emit(state.copyWith(from: from, clearFrom: from == null, to: to, clearTo: to == null));
    load();
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
