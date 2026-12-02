import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'automations_repository.dart';

class OutboxState extends Equatable {
  final List<dynamic> items;
  final String status;
  final bool loading;
  final String? error;
  final String? snackbarError;

  const OutboxState({this.items = const [], this.status = 'ready', this.loading = true, this.error, this.snackbarError});

  OutboxState copyWith({List<dynamic>? items, String? status, bool? loading, String? error, bool clearError = false, String? snackbarError, bool clearSnackbarError = false}) {
    return OutboxState(
      items: items ?? this.items,
      status: status ?? this.status,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
    );
  }

  @override
  List<Object?> get props => [items, status, loading, error, snackbarError];
}

class OutboxCubit extends SafeCubit<OutboxState> {
  final AutomationsRepository _repo;
  OutboxCubit(this._repo) : super(const OutboxState());

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final items = await _repo.fetchMessages(state.status);
      emit(state.copyWith(items: items, loading: false));
    } on ApiError catch (e) {
      emit(state.copyWith(error: e.message, loading: false));
    }
  }

  void setStatus(String status) {
    if (status == state.status) return;
    emit(state.copyWith(status: status));
    load();
  }

  Future<void> act(String messageId, String status) async {
    try {
      await _repo.actOnMessage(messageId, status);
      await load();
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
    }
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
