import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'member_detail_repository.dart';

class MemberDetailState extends Equatable {
  final Map<String, dynamic>? data;
  final String? error;
  final String? snackbarError;
  // True once anything has changed server-side (PIN reset, edit, archive,
  // freeze/renew) — read by the screen's PopScope to tell the caller to reload.
  final bool changed;
  final String? newPin;

  const MemberDetailState({this.data, this.error, this.snackbarError, this.changed = false, this.newPin});

  MemberDetailState copyWith({Map<String, dynamic>? data, String? error, bool clearError = false, String? snackbarError, bool clearSnackbarError = false, bool? changed, String? newPin, bool clearNewPin = false}) {
    return MemberDetailState(
      data: data ?? this.data,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
      changed: changed ?? this.changed,
      newPin: clearNewPin ? null : (newPin ?? this.newPin),
    );
  }

  @override
  List<Object?> get props => [data, error, snackbarError, changed, newPin];
}

class MemberDetailCubit extends SafeCubit<MemberDetailState> {
  final MemberDetailRepository _repo;
  final String memberId;
  MemberDetailCubit(this._repo, this.memberId) : super(const MemberDetailState());

  Future<void> load() async {
    try {
      final data = await _repo.fetchOne(memberId);
      emit(state.copyWith(data: data, clearError: true));
    } on ApiError catch (e) {
      if (state.data == null) {
        emit(state.copyWith(error: e.message));
      } else {
        emit(state.copyWith(snackbarError: e.message));
      }
    }
  }

  Future<void> resetPin() async {
    try {
      final pin = await _repo.resetPin(memberId);
      emit(state.copyWith(changed: true, newPin: pin));
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
    }
  }

  Future<bool> archive(String reason) async {
    try {
      await _repo.archive(memberId, reason);
      emit(state.copyWith(changed: true));
      return true;
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
      return false;
    }
  }

  Future<bool> updatePhoto(String photoDataUrl) => _mutate(() => _repo.updatePhoto(memberId, photoDataUrl));

  Future<bool> addAttachment(String name, String photoDataUrl) => _mutate(() => _repo.addAttachment(memberId, name, photoDataUrl));

  Future<bool> removeAttachment(String attachmentId) => _mutate(() => _repo.removeAttachment(memberId, attachmentId));

  Future<bool> addMeasurement({required String date, double? weightKg, double? bodyFatPct, double? muscleMassPct}) =>
      _mutate(() => _repo.addMeasurement(memberId, date: date, weightKg: weightKg, bodyFatPct: bodyFatPct, muscleMassPct: muscleMassPct));

  Future<bool> removeMeasurement(String measurementId) => _mutate(() => _repo.removeMeasurement(memberId, measurementId));

  Future<bool> updateConsent({bool? healthDeclaration, bool? liabilityWaiver}) =>
      _mutate(() => _repo.updateConsent(memberId, healthDeclaration: healthDeclaration, liabilityWaiver: liabilityWaiver));

  /// Shared by every Documents-tab action above: run the write, reload the
  /// member (attachments/measurements/consent all live in state.data, so a
  /// reload is the simplest way to reflect the change), report failure as a
  /// snackbar rather than a blocking error since the rest of the page is fine.
  Future<bool> _mutate(Future<void> Function() action) async {
    try {
      await action();
      emit(state.copyWith(changed: true));
      await load();
      return true;
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
      return false;
    }
  }

  void markChanged() => emit(state.copyWith(changed: true));
  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
  void clearNewPin() => emit(state.copyWith(clearNewPin: true));
}
