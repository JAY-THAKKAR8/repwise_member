import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/api_error.dart';
import 'totp_setup_repository.dart';

class TotpSetupState extends Equatable {
  final String? secret;
  final String code;
  final bool loading;
  final String? error;
  final bool enabled;

  const TotpSetupState({this.secret, this.code = '', this.loading = false, this.error, this.enabled = false});

  TotpSetupState copyWith({String? secret, String? code, bool? loading, String? error, bool clearError = false, bool? enabled}) {
    return TotpSetupState(
      secret: secret ?? this.secret,
      code: code ?? this.code,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      enabled: enabled ?? this.enabled,
    );
  }

  @override
  List<Object?> get props => [secret, code, loading, error, enabled];
}

class TotpSetupCubit extends Cubit<TotpSetupState> {
  final TotpSetupRepository _repo;
  TotpSetupCubit(this._repo) : super(const TotpSetupState());

  Future<void> loadSecret() async {
    try {
      final secret = await _repo.fetchSecret();
      emit(state.copyWith(secret: secret));
    } on ApiError catch (e) {
      emit(state.copyWith(error: e.message));
    }
  }

  void setCode(String v) => emit(state.copyWith(code: v));

  Future<void> enable() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      await _repo.enable(state.code.trim());
      emit(state.copyWith(loading: false, enabled: true));
    } on ApiError catch (e) {
      emit(state.copyWith(loading: false, error: e.message));
    }
  }
}
