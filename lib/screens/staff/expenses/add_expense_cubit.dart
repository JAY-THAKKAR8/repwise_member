import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import 'add_expense_repository.dart';

const addExpenseMethods = ['cash', 'upi', 'card', 'bank'];

class AddExpenseState extends Equatable {
  final String category;
  final String method;
  final DateTime date;
  final String? error;
  final bool saving;
  final bool done;

  AddExpenseState({required this.category, this.method = 'cash', DateTime? date, this.error, this.saving = false, this.done = false}) : date = date ?? DateTime.now();

  AddExpenseState copyWith({String? category, String? method, DateTime? date, String? error, bool clearError = false, bool? saving, bool? done}) {
    return AddExpenseState(
      category: category ?? this.category,
      method: method ?? this.method,
      date: date ?? this.date,
      error: clearError ? null : (error ?? this.error),
      saving: saving ?? this.saving,
      done: done ?? this.done,
    );
  }

  @override
  List<Object?> get props => [category, method, date, error, saving, done];
}

class AddExpenseCubit extends Cubit<AddExpenseState> {
  final AddExpenseRepository _repo;
  AddExpenseCubit(this._repo, {required String initialCategory}) : super(AddExpenseState(category: initialCategory));

  void setCategory(String v) => emit(state.copyWith(category: v));
  void setMethod(String v) => emit(state.copyWith(method: v));
  void setDate(DateTime v) => emit(state.copyWith(date: v));

  Future<void> save({required String description, required String amountText, required String vendor, required String reference}) async {
    final amount = double.tryParse(amountText.trim());
    if (amount == null || amount <= 0) {
      emit(state.copyWith(error: 'Enter an amount'));
      return;
    }
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await _repo.create({
        'category': state.category,
        'description': description.trim(),
        'amount': (amount * 100).round(),
        'date': state.date.toIso8601String().substring(0, 10),
        'vendor': vendor.trim(),
        'method': state.method,
        'reference': reference.trim(),
      });
      emit(state.copyWith(saving: false, done: true));
    } on ApiError catch (e) {
      emit(state.copyWith(saving: false, error: e.message));
    }
  }
}
