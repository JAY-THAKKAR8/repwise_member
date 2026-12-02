import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/api_error.dart';
import 'staff_login_repository.dart';

enum LoginOutcome { success, needsCode, totpSetupRequired, failed }

class LoginState extends Equatable {
  final String email;
  final String password;
  final String code;
  final bool needsCode;
  final bool remember;
  final bool obscure;
  final bool loading;
  final String? error;

  const LoginState({
    this.email = '',
    this.password = '',
    this.code = '',
    this.needsCode = false,
    this.remember = true,
    this.obscure = true,
    this.loading = false,
    this.error,
  });

  bool get canSubmit => email.trim().isNotEmpty && password.isNotEmpty && (!needsCode || code.trim().length == 6);

  LoginState copyWith({
    String? email,
    String? password,
    String? code,
    bool? needsCode,
    bool? remember,
    bool? obscure,
    bool? loading,
    String? error,
    bool clearError = false,
  }) {
    return LoginState(
      email: email ?? this.email,
      password: password ?? this.password,
      code: code ?? this.code,
      needsCode: needsCode ?? this.needsCode,
      remember: remember ?? this.remember,
      obscure: obscure ?? this.obscure,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }

  @override
  List<Object?> get props => [email, password, code, needsCode, remember, obscure, loading, error];
}

class LoginCubit extends Cubit<LoginState> {
  final StaffLoginRepository _repo;
  LoginCubit(this._repo) : super(const LoginState());

  void setEmail(String v) => emit(state.copyWith(email: v));
  void setPassword(String v) => emit(state.copyWith(password: v));
  void setCode(String v) => emit(state.copyWith(code: v));
  void setRemember(bool v) => emit(state.copyWith(remember: v));
  void toggleObscure() => emit(state.copyWith(obscure: !state.obscure));

  Future<LoginOutcome> submit() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final r = await _repo.login(email: state.email.trim(), password: state.password, remember: state.remember, code: state.needsCode ? state.code.trim() : null);
      final token = r['token'] as String?;
      if (token != null) await _repo.completeSession(token);
      emit(state.copyWith(loading: false));
      return LoginOutcome.success;
    } on ApiError catch (e) {
      if (e.code == 'otp_required') {
        emit(state.copyWith(loading: false, needsCode: true));
        return LoginOutcome.needsCode;
      }
      if (e.code == 'totp_setup_required') {
        final setupToken = e.data['setupToken'] as String?;
        if (setupToken != null) await _repo.saveSetupToken(setupToken);
        emit(state.copyWith(loading: false));
        return LoginOutcome.totpSetupRequired;
      }
      emit(state.copyWith(loading: false, error: e.message));
      return LoginOutcome.failed;
    }
  }
}
