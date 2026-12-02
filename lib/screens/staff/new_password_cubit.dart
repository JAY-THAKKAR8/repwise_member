import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/api_error.dart';
import 'new_password_repository.dart';

class NewPasswordState extends Equatable {
  final String token;
  final String password;
  final bool loading;
  final String? error;
  final bool done;

  const NewPasswordState({this.token = '', this.password = '', this.loading = false, this.error, this.done = false});

  NewPasswordState copyWith({String? token, String? password, bool? loading, String? error, bool clearError = false, bool? done}) {
    return NewPasswordState(
      token: token ?? this.token,
      password: password ?? this.password,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      done: done ?? this.done,
    );
  }

  @override
  List<Object?> get props => [token, password, loading, error, done];
}

class NewPasswordCubit extends Cubit<NewPasswordState> {
  final NewPasswordRepository _repo;
  NewPasswordCubit(this._repo) : super(const NewPasswordState());

  void setToken(String v) => emit(state.copyWith(token: v));
  void setPassword(String v) => emit(state.copyWith(password: v));

  Future<void> submit() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      await _repo.reset(token: state.token.trim(), password: state.password);
      emit(state.copyWith(loading: false, done: true));
    } on ApiError catch (e) {
      emit(state.copyWith(loading: false, error: e.message));
    }
  }
}
