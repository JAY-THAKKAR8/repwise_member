import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import 'add_lead_repository.dart';

const leadSources = ['walk-in', 'call', 'instagram', 'website', 'whatsapp', 'referral', 'other'];

class AddLeadState extends Equatable {
  final String source;
  final String? error;
  final bool saving;
  final bool done;

  const AddLeadState({this.source = 'walk-in', this.error, this.saving = false, this.done = false});

  AddLeadState copyWith({String? source, String? error, bool clearError = false, bool? saving, bool? done}) {
    return AddLeadState(
      source: source ?? this.source,
      error: clearError ? null : (error ?? this.error),
      saving: saving ?? this.saving,
      done: done ?? this.done,
    );
  }

  @override
  List<Object?> get props => [source, error, saving, done];
}

class AddLeadCubit extends Cubit<AddLeadState> {
  final AddLeadRepository _repo;
  AddLeadCubit(this._repo) : super(const AddLeadState());

  void setSource(String v) => emit(state.copyWith(source: v));

  Future<void> save({required String name, required String phone, required String interest, required String note}) async {
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await _repo.create({
        'name': name.trim(),
        'phone': phone.trim(),
        'source': state.source,
        'interest': interest.trim(),
        'note': note.trim(),
      });
      emit(state.copyWith(saving: false, done: true));
    } on ApiError catch (e) {
      emit(state.copyWith(saving: false, error: e.message));
    }
  }
}
