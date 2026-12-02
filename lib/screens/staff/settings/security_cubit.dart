import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import 'security_repository.dart';

class SecurityState extends Equatable {
  final bool saving;
  final String? error;
  final String? snackbarSuccess;
  final String? snackbarError;

  const SecurityState({this.saving = false, this.error, this.snackbarSuccess, this.snackbarError});

  SecurityState copyWith({
    bool? saving,
    String? error,
    bool clearError = false,
    String? snackbarSuccess,
    bool clearSnackbarSuccess = false,
    String? snackbarError,
    bool clearSnackbarError = false,
  }) {
    return SecurityState(
      saving: saving ?? this.saving,
      error: clearError ? null : (error ?? this.error),
      snackbarSuccess: clearSnackbarSuccess ? null : (snackbarSuccess ?? this.snackbarSuccess),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
    );
  }

  @override
  List<Object?> get props => [saving, error, snackbarSuccess, snackbarError];
}

class SecurityCubit extends Cubit<SecurityState> {
  final SecurityRepository _repo;
  SecurityCubit(this._repo) : super(const SecurityState());

  Future<String?> changePassword(String current, String next) async {
    emit(state.copyWith(saving: true, clearError: true));
    try {
      final token = await _repo.changePassword(current, next);
      emit(state.copyWith(saving: false, snackbarSuccess: 'Password changed'));
      return token;
    } on ApiError catch (e) {
      emit(state.copyWith(saving: false, error: e.message));
      return null;
    }
  }

  Future<bool> disable2fa(String password) async {
    try {
      await _repo.disable2fa(password);
      emit(state.copyWith(snackbarSuccess: 'Two-step sign-in turned off'));
      return true;
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
      return false;
    }
  }

  Future<void> logoutAll() async {
    try {
      await _repo.logoutAll();
    } on ApiError catch (_) {}
  }

  void clearSnackbarSuccess() => emit(state.copyWith(clearSnackbarSuccess: true));
  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
