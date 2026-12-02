import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import 'edit_member_repository.dart';

class EditMemberState extends Equatable {
  final bool whatsapp;
  final bool saving;
  final String? error;
  final bool done;
  // '' means "no photo"; a changed photo is a data: URL staged until save().
  final String photo;

  const EditMemberState({this.whatsapp = false, this.saving = false, this.error, this.done = false, this.photo = ''});

  EditMemberState copyWith({bool? whatsapp, bool? saving, String? error, bool clearError = false, bool? done, String? photo}) {
    return EditMemberState(
      whatsapp: whatsapp ?? this.whatsapp,
      saving: saving ?? this.saving,
      error: clearError ? null : (error ?? this.error),
      done: done ?? this.done,
      photo: photo ?? this.photo,
    );
  }

  @override
  List<Object?> get props => [whatsapp, saving, error, done, photo];
}

class EditMemberCubit extends Cubit<EditMemberState> {
  final EditMemberRepository _repo;
  final String memberId;
  EditMemberCubit(this._repo, this.memberId, {bool initialWhatsapp = false, String initialPhoto = ''}) : super(EditMemberState(whatsapp: initialWhatsapp, photo: initialPhoto));

  void setWhatsapp(bool v) => emit(state.copyWith(whatsapp: v));

  /// A freshly-picked photo is a data: URL; an unchanged existing photo stays
  /// as whatever /api/files/:id path it already was — only overwritten in the
  /// PATCH body when it actually changed (checked by the caller).
  void setPhoto(String dataUrl) => emit(state.copyWith(photo: dataUrl));

  Future<void> save({required String name, required String phone, required String email, required String address, String? initialPhoto}) async {
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await _repo.update(memberId, {
        'name': name.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'address': address.trim(),
        'whatsappOptIn': state.whatsapp,
        if (state.photo != (initialPhoto ?? '')) 'photo': state.photo,
      });
      emit(state.copyWith(saving: false, done: true));
    } on ApiError catch (e) {
      emit(state.copyWith(saving: false, error: e.message));
    }
  }
}
