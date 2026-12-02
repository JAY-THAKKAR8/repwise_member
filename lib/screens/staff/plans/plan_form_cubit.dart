import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import 'plan_form_repository.dart';

class PlanFormState extends Equatable {
  final String kind;
  final String color;
  final bool active;
  final String? error;
  final bool saving;
  final bool done;

  const PlanFormState({this.kind = 'membership', this.color = 'blue', this.active = true, this.error, this.saving = false, this.done = false});

  PlanFormState copyWith({String? kind, String? color, bool? active, String? error, bool clearError = false, bool? saving, bool? done}) {
    return PlanFormState(
      kind: kind ?? this.kind,
      color: color ?? this.color,
      active: active ?? this.active,
      error: clearError ? null : (error ?? this.error),
      saving: saving ?? this.saving,
      done: done ?? this.done,
    );
  }

  @override
  List<Object?> get props => [kind, color, active, error, saving, done];
}

class PlanFormCubit extends Cubit<PlanFormState> {
  final PlanFormRepository _repo;
  final String? planId;
  PlanFormCubit(this._repo, {this.planId, String kind = 'membership', String color = 'blue', bool active = true}) : super(PlanFormState(kind: kind, color: color, active: active));

  void setKind(String v) => emit(state.copyWith(kind: v));
  void setColor(String v) => emit(state.copyWith(color: v));
  void setActive(bool v) => emit(state.copyWith(active: v));

  Future<void> save({
    required String name,
    required String priceText,
    required String joiningFeeText,
    required String monthsText,
    required String daysText,
    required String sessionsText,
    required String maxFreezeText,
  }) async {
    emit(state.copyWith(saving: true, clearError: true));
    final body = {
      'name': name.trim(),
      'kind': state.kind,
      'months': state.kind == 'pt' ? 0 : int.tryParse(monthsText) ?? 0,
      'days': state.kind == 'pt' ? 0 : int.tryParse(daysText) ?? 0,
      'sessions': state.kind == 'pt' ? int.tryParse(sessionsText) ?? 0 : 0,
      'price': ((double.tryParse(priceText) ?? 0) * 100).round(),
      'joiningFee': ((double.tryParse(joiningFeeText) ?? 0) * 100).round(),
      'maxFreezeDays': int.tryParse(maxFreezeText) ?? 0,
      'color': state.color,
      'active': state.active,
    };
    try {
      if (planId != null) {
        await _repo.update(planId!, body);
      } else {
        await _repo.create(body);
      }
      emit(state.copyWith(saving: false, done: true));
    } on ApiError catch (e) {
      emit(state.copyWith(saving: false, error: e.message));
    }
  }
}
