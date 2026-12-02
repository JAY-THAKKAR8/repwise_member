import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import 'admission_repository.dart';

const paymentMethods = ['cash', 'upi', 'card', 'bank'];

class AdmissionState extends Equatable {
  final int step;
  final String name;
  final String phone;
  final String email;
  final String discountText;
  final String paymentText;
  final List<dynamic> plans;
  final bool loadingPlans;
  final String? planId;
  final String method;
  final bool consent;
  final bool whatsapp;
  final String? error;
  final bool saving;

  const AdmissionState({
    this.step = 0,
    this.name = '',
    this.phone = '',
    this.email = '',
    this.discountText = '0',
    this.paymentText = '',
    this.plans = const [],
    this.loadingPlans = true,
    this.planId,
    this.method = 'cash',
    this.consent = false,
    this.whatsapp = false,
    this.error,
    this.saving = false,
  });

  Map<String, dynamic>? get selectedPlan => plans.cast<Map<String, dynamic>?>().firstWhere((p) => p?['_id'] == planId, orElse: () => null);

  int get discountPaise => ((double.tryParse(discountText) ?? 0) * 100).round();

  int get planTotal {
    final plan = selectedPlan;
    if (plan == null) return 0;
    final price = (plan['price'] as num?)?.toInt() ?? 0;
    final joining = (plan['joiningFee'] as num?)?.toInt() ?? 0;
    return (price + joining - discountPaise).clamp(0, 1 << 30);
  }

  bool get step1Valid => name.trim().isNotEmpty && phone.trim().length == 10 && consent;

  AdmissionState copyWith({
    int? step,
    String? name,
    String? phone,
    String? email,
    String? discountText,
    String? paymentText,
    List<dynamic>? plans,
    bool? loadingPlans,
    String? planId,
    bool clearPlanId = false,
    String? method,
    bool? consent,
    bool? whatsapp,
    String? error,
    bool clearError = false,
    bool? saving,
  }) {
    return AdmissionState(
      step: step ?? this.step,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      discountText: discountText ?? this.discountText,
      paymentText: paymentText ?? this.paymentText,
      plans: plans ?? this.plans,
      loadingPlans: loadingPlans ?? this.loadingPlans,
      planId: clearPlanId ? null : (planId ?? this.planId),
      method: method ?? this.method,
      consent: consent ?? this.consent,
      whatsapp: whatsapp ?? this.whatsapp,
      error: clearError ? null : (error ?? this.error),
      saving: saving ?? this.saving,
    );
  }

  @override
  List<Object?> get props => [step, name, phone, email, discountText, paymentText, plans, loadingPlans, planId, method, consent, whatsapp, error, saving];
}

class AdmissionCubit extends Cubit<AdmissionState> {
  final AdmissionRepository _repo;
  final String? _leadId;
  AdmissionCubit(this._repo, {String? prefillName, String? prefillPhone, String? leadId})
      : _leadId = leadId,
        super(AdmissionState(name: prefillName ?? '', phone: prefillPhone ?? ''));

  Future<void> loadPlans() async {
    try {
      final plans = await _repo.fetchActivePlans();
      emit(state.copyWith(plans: plans, loadingPlans: false));
    } on ApiError catch (_) {
      emit(state.copyWith(loadingPlans: false));
    }
  }

  void setName(String v) => emit(state.copyWith(name: v));
  void setPhone(String v) => emit(state.copyWith(phone: v));
  void setEmail(String v) => emit(state.copyWith(email: v));
  void setDiscountText(String v) => emit(state.copyWith(discountText: v));
  void setPaymentText(String v) => emit(state.copyWith(paymentText: v));
  void setPlanId(String? v) => emit(v == null ? state.copyWith(clearPlanId: true) : state.copyWith(planId: v));
  void setMethod(String v) => emit(state.copyWith(method: v));
  void setConsent(bool v) => emit(state.copyWith(consent: v));
  void setWhatsapp(bool v) => emit(state.copyWith(whatsapp: v));
  void goToStep(int step) => emit(state.copyWith(step: step, clearError: true));

  bool goToPlanStep() {
    if (!state.step1Valid) {
      emit(state.copyWith(error: 'Enter a name and 10-digit phone, and confirm consent.'));
      return false;
    }
    emit(state.copyWith(step: 1, clearError: true));
    return true;
  }

  void goToPaymentStep() {
    // Prefill with the discounted total — still a plain editable field, so
    // the desk can collect a partial amount instead.
    final prefill = state.paymentText.isEmpty && state.planId != null ? (state.planTotal / 100).toStringAsFixed(state.planTotal % 100 == 0 ? 0 : 2) : state.paymentText;
    emit(state.copyWith(step: 2, paymentText: prefill));
  }

  Future<Map<String, dynamic>?> finish() async {
    emit(state.copyWith(saving: true, clearError: true));
    try {
      final body = <String, dynamic>{
        'name': state.name.trim(),
        'phone': state.phone.trim(),
        'email': state.email.trim(),
        'consent': {'given': true, 'whatsapp': state.whatsapp},
        if (_leadId != null) 'leadId': _leadId,
      };
      if (state.planId != null) {
        body['planId'] = state.planId;
        body['discount'] = state.discountPaise;
        final payAmount = double.tryParse(state.paymentText) ?? 0;
        if (payAmount > 0) body['payment'] = {'amount': (payAmount * 100).round(), 'method': state.method};
      }
      final member = await _repo.createMember(body);
      emit(state.copyWith(saving: false));
      return member;
    } on ApiError catch (e) {
      emit(state.copyWith(saving: false, error: e.message));
      return null;
    }
  }
}
