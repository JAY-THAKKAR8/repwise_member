import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import 'record_payment_repository.dart';

class RecordPaymentState extends Equatable {
  final List<dynamic> invoices;
  final Map<String, dynamic>? selected;
  final String method;
  final String? error;
  final bool loading;
  final bool submitting;
  final bool done;

  const RecordPaymentState({this.invoices = const [], this.selected, this.method = 'cash', this.error, this.loading = true, this.submitting = false, this.done = false});

  RecordPaymentState copyWith({
    List<dynamic>? invoices,
    Map<String, dynamic>? selected,
    String? method,
    String? error,
    bool clearError = false,
    bool? loading,
    bool? submitting,
    bool? done,
  }) {
    return RecordPaymentState(
      invoices: invoices ?? this.invoices,
      selected: selected ?? this.selected,
      method: method ?? this.method,
      error: clearError ? null : (error ?? this.error),
      loading: loading ?? this.loading,
      submitting: submitting ?? this.submitting,
      done: done ?? this.done,
    );
  }

  @override
  List<Object?> get props => [invoices, selected, method, error, loading, submitting, done];
}

class RecordPaymentCubit extends Cubit<RecordPaymentState> {
  final RecordPaymentRepository _repo;
  RecordPaymentCubit(this._repo) : super(const RecordPaymentState());

  Future<void> load(String memberName) async {
    try {
      final invoices = await _repo.fetchOpenInvoices(memberName);
      emit(state.copyWith(invoices: invoices, loading: false));
    } on ApiError catch (e) {
      emit(state.copyWith(error: e.message, loading: false));
    }
  }

  void selectInvoice(Map<String, dynamic> invoice) => emit(state.copyWith(selected: invoice));
  void setMethod(String v) => emit(state.copyWith(method: v));

  Future<void> submit(String amountText) async {
    final invoice = state.selected;
    final amount = double.tryParse(amountText.trim());
    if (invoice == null || amount == null || amount <= 0) return;
    emit(state.copyWith(submitting: true, clearError: true));
    try {
      await _repo.recordPayment(invoice['_id'].toString(), amountPaise: (amount * 100).round(), method: state.method);
      emit(state.copyWith(submitting: false, done: true));
    } on ApiError catch (e) {
      emit(state.copyWith(submitting: false, error: e.message));
    }
  }
}
