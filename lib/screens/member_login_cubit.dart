import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../core/api_error.dart';
import 'member_login_repository.dart';

enum LoginStep { phone, gymPick, pin }
enum Role { member, staff }

enum SubmitPinOutcome { success, failed, rateLimited }

class MemberLoginState extends Equatable {
  final LoginStep step;
  final Role role;
  final String phone;
  final String pin;
  final List<GymOption> gyms;
  final String? gymId;
  final String? error;
  final bool loading;

  const MemberLoginState({
    this.step = LoginStep.phone,
    this.role = Role.member,
    this.phone = '',
    this.pin = '',
    this.gyms = const [],
    this.gymId,
    this.error,
    this.loading = false,
  });

  MemberLoginState copyWith({
    LoginStep? step,
    Role? role,
    String? phone,
    String? pin,
    List<GymOption>? gyms,
    String? gymId,
    String? error,
    bool clearError = false,
    bool? loading,
  }) {
    return MemberLoginState(
      step: step ?? this.step,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      pin: pin ?? this.pin,
      gyms: gyms ?? this.gyms,
      gymId: gymId ?? this.gymId,
      error: clearError ? null : (error ?? this.error),
      loading: loading ?? this.loading,
    );
  }

  @override
  List<Object?> get props => [step, role, phone, pin, gyms, gymId, error, loading];
}

class MemberLoginCubit extends Cubit<MemberLoginState> {
  final MemberLoginRepository _repo;
  MemberLoginCubit(this._repo) : super(const MemberLoginState());

  Future<void> loadLastRole() async {
    final role = await _repo.readLastRole();
    if (role == 'staff') emit(state.copyWith(role: Role.staff));
  }

  void setRole(Role role) => emit(state.copyWith(role: role));
  void setPhone(String v) => emit(state.copyWith(phone: v));
  void setPin(String v) => emit(state.copyWith(pin: v));

  Future<void> submitPhone() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final gyms = await _repo.resolveGym(state.phone.trim());
      if (gyms.isEmpty) {
        emit(state.copyWith(loading: false, error: 'No account found for this number. Ask the front desk to check it was entered correctly.'));
      } else if (gyms.length == 1) {
        emit(state.copyWith(loading: false, gymId: gyms.first.gymId, step: LoginStep.pin));
      } else {
        emit(state.copyWith(loading: false, gyms: gyms, step: LoginStep.gymPick));
      }
    } on ApiError catch (e) {
      emit(state.copyWith(loading: false, error: e.message));
    }
  }

  void pickGym(String gymId) => emit(state.copyWith(gymId: gymId, step: LoginStep.pin));

  void backToPhone() => emit(state.copyWith(step: LoginStep.phone, pin: '', clearError: true));

  Future<SubmitPinOutcome> submitPin() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      await _repo.login(phone: state.phone.trim(), gymId: state.gymId!, pin: state.pin);
      await _repo.saveLastRole('member');
      emit(state.copyWith(loading: false));
      return SubmitPinOutcome.success;
    } on ApiError catch (e) {
      final rateLimited = e.code == 'rate_limited';
      emit(state.copyWith(loading: false, error: e.message, pin: rateLimited ? '' : state.pin));
      return rateLimited ? SubmitPinOutcome.rateLimited : SubmitPinOutcome.failed;
    }
  }
}
