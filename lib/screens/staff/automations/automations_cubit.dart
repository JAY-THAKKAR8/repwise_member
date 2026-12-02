import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'automations_repository.dart';

class AutomationsState extends Equatable {
  final List<dynamic> rules;
  final bool whatsappConnected;
  final bool loading;
  final bool running;
  final String? error;
  final String? snackbarError;
  final String? toast;

  const AutomationsState({this.rules = const [], this.whatsappConnected = false, this.loading = true, this.running = false, this.error, this.snackbarError, this.toast});

  AutomationsState copyWith({
    List<dynamic>? rules,
    bool? whatsappConnected,
    bool? loading,
    bool? running,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
    String? toast,
    bool clearToast = false,
  }) {
    return AutomationsState(
      rules: rules ?? this.rules,
      whatsappConnected: whatsappConnected ?? this.whatsappConnected,
      loading: loading ?? this.loading,
      running: running ?? this.running,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
      toast: clearToast ? null : (toast ?? this.toast),
    );
  }

  @override
  List<Object?> get props => [rules, whatsappConnected, loading, running, error, snackbarError, toast];
}

class AutomationsCubit extends SafeCubit<AutomationsState> {
  final AutomationsRepository _repo;
  AutomationsCubit(this._repo) : super(const AutomationsState());

  Future<void> load() async {
    try {
      final r = await _repo.fetchRules();
      emit(state.copyWith(rules: (r['rules'] as List?) ?? [], whatsappConnected: r['whatsappConnected'] == true, loading: false, clearError: true));
    } on ApiError catch (e) {
      if (state.rules.isEmpty) {
        emit(state.copyWith(error: e.message, loading: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false));
      }
    }
  }

  Future<void> runNow() async {
    emit(state.copyWith(running: true));
    try {
      final queued = await _repo.runNow();
      emit(state.copyWith(toast: 'Queued $queued message(s)'));
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
    } finally {
      if (!isClosed) emit(state.copyWith(running: false));
    }
  }

  /// Optimistic toggle with rollback — same reasoning as LeadsCubit.moveStage:
  /// new map instances so Equatable actually sees the change either way.
  Future<void> toggleRule(String key, bool enabled) async {
    final idx = state.rules.indexWhere((r) => (r as Map)['key'] == key);
    if (idx == -1) return;
    final optimistic = [...state.rules];
    optimistic[idx] = {...(optimistic[idx] as Map), 'enabled': enabled};
    emit(state.copyWith(rules: optimistic));
    try {
      await _repo.toggleRule(key, enabled);
    } on ApiError catch (e) {
      final reverted = [...state.rules];
      final revertIdx = reverted.indexWhere((r) => (r as Map)['key'] == key);
      if (revertIdx != -1) reverted[revertIdx] = {...(reverted[revertIdx] as Map), 'enabled': !enabled};
      emit(state.copyWith(rules: reverted, snackbarError: e.message));
    }
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
  void clearToast() => emit(state.copyWith(clearToast: true));
}
