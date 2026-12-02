import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import 'renew_plan_repository.dart';

class RenewPlanState extends Equatable {
  final List<dynamic> plans;
  final bool loadingPlans;
  final String? planId;
  final String method;
  final String? error;
  final bool saving;
  final bool done;

  const RenewPlanState({this.plans = const [], this.loadingPlans = true, this.planId, this.method = 'cash', this.error, this.saving = false, this.done = false});

  RenewPlanState copyWith({List<dynamic>? plans, bool? loadingPlans, String? planId, String? method, String? error, bool clearError = false, bool? saving, bool? done}) {
    return RenewPlanState(
      plans: plans ?? this.plans,
      loadingPlans: loadingPlans ?? this.loadingPlans,
      planId: planId ?? this.planId,
      method: method ?? this.method,
      error: clearError ? null : (error ?? this.error),
      saving: saving ?? this.saving,
      done: done ?? this.done,
    );
  }

  @override
  List<Object?> get props => [plans, loadingPlans, planId, method, error, saving, done];
}

class RenewPlanCubit extends Cubit<RenewPlanState> {
  final RenewPlanRepository _repo;
  final String memberId;
  RenewPlanCubit(this._repo, this.memberId) : super(const RenewPlanState());

  Future<void> loadPlans() async {
    try {
      final plans = await _repo.fetchActivePlans();
      emit(state.copyWith(plans: plans, loadingPlans: false));
    } on ApiError catch (_) {
      emit(state.copyWith(loadingPlans: false));
    }
  }

  void setPlanId(String? v) => emit(state.copyWith(planId: v));
  void setMethod(String v) => emit(state.copyWith(method: v));

  Future<void> save({required String discountText, required String paymentText}) async {
    if (state.planId == null) {
      emit(state.copyWith(error: 'Choose a plan'));
      return;
    }
    emit(state.copyWith(saving: true, clearError: true));
    try {
      final body = <String, dynamic>{'planId': state.planId, 'discount': ((double.tryParse(discountText) ?? 0) * 100).round()};
      final payAmount = double.tryParse(paymentText) ?? 0;
      if (payAmount > 0) body['payment'] = {'amount': (payAmount * 100).round(), 'method': state.method};
      await _repo.renew(memberId, body);
      emit(state.copyWith(saving: false, done: true));
    } on ApiError catch (e) {
      emit(state.copyWith(saving: false, error: e.message));
    }
  }
}
