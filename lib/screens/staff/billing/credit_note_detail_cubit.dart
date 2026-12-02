import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'credit_note_detail_repository.dart';

class CreditNoteDetailState extends Equatable {
  final Map<String, dynamic>? data;
  final String? error;

  const CreditNoteDetailState({this.data, this.error});

  CreditNoteDetailState copyWith({Map<String, dynamic>? data, String? error}) => CreditNoteDetailState(data: data ?? this.data, error: error ?? this.error);

  @override
  List<Object?> get props => [data, error];
}

class CreditNoteDetailCubit extends SafeCubit<CreditNoteDetailState> {
  final CreditNoteDetailRepository _repo;
  final String creditNoteId;
  CreditNoteDetailCubit(this._repo, this.creditNoteId) : super(const CreditNoteDetailState());

  Future<void> load() async {
    try {
      final data = await _repo.fetchOne(creditNoteId);
      emit(state.copyWith(data: data));
    } on ApiError catch (e) {
      emit(state.copyWith(error: e.message));
    }
  }
}
