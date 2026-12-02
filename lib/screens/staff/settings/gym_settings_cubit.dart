import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'gym_settings_repository.dart';

class GymSettingsState extends Equatable {
  final Map<String, dynamic>? gym;
  final bool loading;
  final bool saving;
  final String? error;

  const GymSettingsState({this.gym, this.loading = true, this.saving = false, this.error});

  GymSettingsState copyWith({Map<String, dynamic>? gym, bool? loading, bool? saving, String? error, bool clearError = false}) {
    return GymSettingsState(
      gym: gym ?? this.gym,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      error: clearError ? null : (error ?? this.error),
    );
  }

  @override
  List<Object?> get props => [gym, loading, saving, error];
}

class GymSettingsCubit extends SafeCubit<GymSettingsState> {
  final GymSettingsRepository _repo;
  GymSettingsCubit(this._repo) : super(const GymSettingsState());

  Future<void> load() async {
    try {
      // The edit form itself always wants a fresh read, not whatever another
      // screen's cached read happened to be.
      final gym = await _repo.fetchGym(forceRefresh: true);
      emit(state.copyWith(gym: gym, loading: false, clearError: true));
    } on ApiError catch (e) {
      emit(state.copyWith(error: e.message, loading: false));
    }
  }

  Future<bool> save(Map<String, dynamic> body) async {
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await _repo.save(body);
      return true;
    } on ApiError catch (e) {
      emit(state.copyWith(error: e.message));
      return false;
    } finally {
      if (!isClosed) emit(state.copyWith(saving: false));
    }
  }
}
