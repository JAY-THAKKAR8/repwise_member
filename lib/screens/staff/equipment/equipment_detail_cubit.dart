import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'equipment_detail_repository.dart';

class EquipmentDetailState extends Equatable {
  final Map<String, dynamic>? equipment;
  final List<dynamic> logs;
  final String? error;
  final String? snackbarError;
  final bool changed;

  const EquipmentDetailState({this.equipment, this.logs = const [], this.error, this.snackbarError, this.changed = false});

  EquipmentDetailState copyWith({Map<String, dynamic>? equipment, List<dynamic>? logs, String? error, String? snackbarError, bool clearSnackbarError = false, bool? changed}) {
    return EquipmentDetailState(
      equipment: equipment ?? this.equipment,
      logs: logs ?? this.logs,
      error: error ?? this.error,
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
      changed: changed ?? this.changed,
    );
  }

  @override
  List<Object?> get props => [equipment, logs, error, snackbarError, changed];
}

class EquipmentDetailCubit extends SafeCubit<EquipmentDetailState> {
  final EquipmentDetailRepository _repo;
  final String id;
  EquipmentDetailCubit(this._repo, this.id) : super(const EquipmentDetailState());

  Future<void> load() async {
    try {
      final r = await _repo.fetchOne(id);
      emit(state.copyWith(equipment: (r['equipment'] as Map).cast<String, dynamic>(), logs: (r['serviceLogs'] as List?) ?? []));
    } on ApiError catch (e) {
      emit(state.copyWith(error: e.message));
    }
  }

  Future<void> setStatus(String status, String reason) async {
    try {
      await _repo.setStatus(id, status, reason);
      emit(state.copyWith(changed: true));
      await load();
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
    }
  }

  Future<void> logService({required String type, required String description, required int cost}) async {
    try {
      await _repo.logService(id, type: type, description: description, cost: cost);
      emit(state.copyWith(changed: true));
      await load();
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
    }
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
