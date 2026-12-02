import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import 'new_invoice_repository.dart';

class NewInvoiceState extends Equatable {
  final List<dynamic> results;
  final Map<String, dynamic>? member;
  // The screen keeps one TextEditingController per line locally (free text
  // can't live in Equatable state cheaply); this is just the count so the
  // cubit can drive "+ Add line" without the screen calling setState.
  final int lineCount;
  final String method;
  final String? error;
  final bool saving;
  final bool done;

  const NewInvoiceState({this.results = const [], this.member, this.lineCount = 1, this.method = 'cash', this.error, this.saving = false, this.done = false});

  NewInvoiceState copyWith({
    List<dynamic>? results,
    Map<String, dynamic>? member,
    bool clearMember = false,
    int? lineCount,
    String? method,
    String? error,
    bool clearError = false,
    bool? saving,
    bool? done,
  }) {
    return NewInvoiceState(
      results: results ?? this.results,
      member: clearMember ? null : (member ?? this.member),
      lineCount: lineCount ?? this.lineCount,
      method: method ?? this.method,
      error: clearError ? null : (error ?? this.error),
      saving: saving ?? this.saving,
      done: done ?? this.done,
    );
  }

  @override
  List<Object?> get props => [results, member, lineCount, method, error, saving, done];
}

class NewInvoiceCubit extends Cubit<NewInvoiceState> {
  final NewInvoiceRepository _repo;
  Timer? _debounce;
  NewInvoiceCubit(this._repo) : super(const NewInvoiceState());

  void searchChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(q));
  }

  Future<void> _search(String q) async {
    if (q.trim().isEmpty) {
      emit(state.copyWith(results: const []));
      return;
    }
    try {
      final results = await _repo.searchMembers(q);
      emit(state.copyWith(results: results));
    } on ApiError catch (_) {}
  }

  void pickMember(Map<String, dynamic> member) => emit(state.copyWith(member: member, results: const []));
  void clearMember() => emit(state.copyWith(clearMember: true));
  void addLine() => emit(state.copyWith(lineCount: state.lineCount + 1));
  void setMethod(String v) => emit(state.copyWith(method: v));

  Future<void> save({required List<Map<String, dynamic>> lines, required String paymentText}) async {
    if (state.member == null) {
      emit(state.copyWith(error: 'Pick a member'));
      return;
    }
    emit(state.copyWith(saving: true, clearError: true));
    try {
      final body = <String, dynamic>{'memberId': state.member!['_id'], 'lines': lines};
      final payAmount = double.tryParse(paymentText) ?? 0;
      if (payAmount > 0) body['payment'] = {'amount': (payAmount * 100).round(), 'method': state.method};
      await _repo.createInvoice(body);
      emit(state.copyWith(saving: false, done: true));
    } on ApiError catch (e) {
      emit(state.copyWith(saving: false, error: e.message));
    }
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    return super.close();
  }
}
