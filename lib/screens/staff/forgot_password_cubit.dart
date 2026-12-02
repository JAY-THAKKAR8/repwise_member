import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/api_error.dart';
import 'forgot_password_repository.dart';

class ForgotPasswordState extends Equatable {
  final String email;
  final bool sent;
  final bool loading;
  final String? error;

  const ForgotPasswordState({this.email = '', this.sent = false, this.loading = false, this.error});

  ForgotPasswordState copyWith({String? email, bool? sent, bool? loading, String? error, bool clearError = false}) {
    return ForgotPasswordState(
      email: email ?? this.email,
      sent: sent ?? this.sent,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }

  @override
  List<Object?> get props => [email, sent, loading, error];
}

class ForgotPasswordCubit extends Cubit<ForgotPasswordState> {
  final ForgotPasswordRepository _repo;
  ForgotPasswordCubit(this._repo) : super(const ForgotPasswordState());

  void setEmail(String v) => emit(state.copyWith(email: v));

  Future<void> send() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      await _repo.sendResetLink(state.email.trim());
      emit(state.copyWith(loading: false, sent: true));
    } on ApiError catch (e) {
      emit(state.copyWith(loading: false, error: e.message));
    }
  }
}
