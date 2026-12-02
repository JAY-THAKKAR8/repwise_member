import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import '../staff_session.dart';
import 'billing_repository.dart';

bool get _isOwner => StaffSession.instance.user?.role == 'owner';

class BillingState extends Equatable {
  final Map<String, dynamic>? sub;
  final List<dynamic> payments;
  final bool loading;
  final bool firstLoad;
  final bool paying;
  final String? error;
  final String? snackbarError;
  final String? paymentUrl;

  const BillingState({this.sub, this.payments = const [], this.loading = true, this.firstLoad = true, this.paying = false, this.error, this.snackbarError, this.paymentUrl});

  BillingState copyWith({
    Map<String, dynamic>? sub,
    List<dynamic>? payments,
    bool? loading,
    bool? firstLoad,
    bool? paying,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
    String? paymentUrl,
    bool clearPaymentUrl = false,
  }) {
    return BillingState(
      sub: sub ?? this.sub,
      payments: payments ?? this.payments,
      loading: loading ?? this.loading,
      firstLoad: firstLoad ?? this.firstLoad,
      paying: paying ?? this.paying,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
      paymentUrl: clearPaymentUrl ? null : (paymentUrl ?? this.paymentUrl),
    );
  }

  @override
  List<Object?> get props => [sub, payments, loading, firstLoad, paying, error, snackbarError, paymentUrl];
}

class BillingCubit extends SafeCubit<BillingState> {
  final BillingRepository _repo;
  BillingCubit(this._repo) : super(const BillingState());

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final sub = await _repo.fetchSubscription();
      final payments = _isOwner ? await _repo.fetchPayments() : <dynamic>[];
      emit(state.copyWith(sub: sub, payments: payments, loading: false, firstLoad: false));
    } on ApiError catch (e) {
      if (state.firstLoad) {
        emit(state.copyWith(error: e.message, loading: false, firstLoad: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false, firstLoad: false));
      }
    }
  }

  Future<void> pay(int months) async {
    emit(state.copyWith(paying: true));
    try {
      final url = await _repo.pay(months);
      emit(state.copyWith(paymentUrl: url, clearPaymentUrl: url == null));
      await load();
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
    } finally {
      if (!isClosed) emit(state.copyWith(paying: false));
    }
  }

  Future<void> cancelPayment(String id) async {
    try {
      await _repo.cancelPayment(id);
      await load();
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
    }
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
  void clearPaymentUrl() => emit(state.copyWith(clearPaymentUrl: true));
}
