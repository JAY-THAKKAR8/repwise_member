import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'invoice_detail_repository.dart';

class InvoiceDetailState extends Equatable {
  final Map<String, dynamic>? data;
  final String? error;
  final String? snackbarError;
  final bool changed;

  const InvoiceDetailState({this.data, this.error, this.snackbarError, this.changed = false});

  InvoiceDetailState copyWith({Map<String, dynamic>? data, String? error, bool clearError = false, String? snackbarError, bool clearSnackbarError = false, bool? changed}) {
    return InvoiceDetailState(
      data: data ?? this.data,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
      changed: changed ?? this.changed,
    );
  }

  @override
  List<Object?> get props => [data, error, snackbarError, changed];
}

class InvoiceDetailCubit extends SafeCubit<InvoiceDetailState> {
  final InvoiceDetailRepository _repo;
  final String invoiceId;
  InvoiceDetailCubit(this._repo, this.invoiceId) : super(const InvoiceDetailState());

  Future<void> load() async {
    try {
      final data = await _repo.fetchOne(invoiceId);
      emit(state.copyWith(data: data, clearError: true));
    } on ApiError catch (e) {
      if (state.data == null) {
        emit(state.copyWith(error: e.message));
      } else {
        emit(state.copyWith(snackbarError: e.message));
      }
    }
  }

  Future<bool> voidInvoice(String reason) async {
    try {
      await _repo.voidInvoice(invoiceId, reason);
      emit(state.copyWith(changed: true));
      await load();
      return true;
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
      return false;
    }
  }

  Future<bool> creditNote(Map<String, dynamic> body) async {
    try {
      await _repo.creditNote(invoiceId, body);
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
}
