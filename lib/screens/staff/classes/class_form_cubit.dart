import 'package:equatable/equatable.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'classes_repository.dart';

class ClassFormState extends Equatable {
  final List<dynamic> trainers;
  final bool loadingTrainers;
  final bool saving;
  final bool deleting;
  final String? error;
  final String? snackbarError;
  // Set once save()/delete() succeeds — the screen pops(true) on seeing this,
  // rather than the cubit knowing about Navigator.
  final bool done;
  final bool deleted;
  // null = not loaded yet (new class, or edit before the roster fetch lands).
  final List<dynamic>? roster;
  final bool rosterLoading;
  final int rosterPrice;

  const ClassFormState({
    this.trainers = const [],
    this.loadingTrainers = true,
    this.saving = false,
    this.deleting = false,
    this.error,
    this.snackbarError,
    this.done = false,
    this.deleted = false,
    this.roster,
    this.rosterLoading = false,
    this.rosterPrice = 0,
  });

  ClassFormState copyWith({
    List<dynamic>? trainers,
    bool? loadingTrainers,
    bool? saving,
    bool? deleting,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
    bool? done,
    bool? deleted,
    List<dynamic>? roster,
    bool? rosterLoading,
    int? rosterPrice,
  }) {
    return ClassFormState(
      trainers: trainers ?? this.trainers,
      loadingTrainers: loadingTrainers ?? this.loadingTrainers,
      saving: saving ?? this.saving,
      deleting: deleting ?? this.deleting,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
      done: done ?? this.done,
      deleted: deleted ?? this.deleted,
      roster: roster ?? this.roster,
      rosterLoading: rosterLoading ?? this.rosterLoading,
      rosterPrice: rosterPrice ?? this.rosterPrice,
    );
  }

  @override
  List<Object?> get props => [trainers, loadingTrainers, saving, deleting, error, snackbarError, done, deleted, roster, rosterLoading, rosterPrice];
}

class ClassFormCubit extends SafeCubit<ClassFormState> {
  final ClassesRepository _repo;
  final String? classId;
  ClassFormCubit(this._repo, {this.classId}) : super(const ClassFormState());

  Future<void> loadTrainers() async {
    try {
      final trainers = await _repo.fetchTrainers();
      emit(state.copyWith(trainers: trainers, loadingTrainers: false));
    } on ApiError catch (e) {
      emit(state.copyWith(loadingTrainers: false, snackbarError: e.message));
    }
  }

  Future<void> loadRoster() async {
    if (classId == null) return;
    emit(state.copyWith(rosterLoading: true));
    try {
      final r = await _repo.fetchBilling(classId!);
      emit(state.copyWith(roster: r.items, rosterPrice: r.price, rosterLoading: false));
    } on ApiError catch (e) {
      emit(state.copyWith(rosterLoading: false, snackbarError: e.message));
    }
  }

  Future<void> save(Map<String, dynamic> body, {List<int>? days}) async {
    emit(state.copyWith(saving: true, clearError: true));
    try {
      if (classId == null) {
        await _repo.create(body, days ?? const [0]);
      } else {
        await _repo.update(classId!, body);
      }
      emit(state.copyWith(saving: false, done: true));
    } on ApiError catch (e) {
      emit(state.copyWith(saving: false, error: e.message));
    }
  }

  Future<void> delete() async {
    if (classId == null) return;
    emit(state.copyWith(deleting: true));
    try {
      await _repo.delete(classId!);
      emit(state.copyWith(deleting: false, deleted: true));
    } on ApiError catch (e) {
      emit(state.copyWith(deleting: false, snackbarError: e.message));
    }
  }

  /// Returns the server response ({invoiceId, invoiceTotal}) on success so
  /// the screen can show the same "invoice created" toast web does, or null
  /// on failure (snackbarError already set).
  Future<Map<String, dynamic>?> enroll(String memberId) async {
    if (classId == null) return null;
    try {
      final r = await _repo.enroll(classId!, memberId);
      await loadRoster();
      return r;
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
      return null;
    }
  }

  Future<Map<String, dynamic>?> charge(String memberId) async {
    if (classId == null) return null;
    try {
      final r = await _repo.charge(classId!, memberId);
      await loadRoster();
      return r;
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
      return null;
    }
  }

  Future<void> unenroll(String memberId) async {
    if (classId == null) return;
    try {
      await _repo.unenroll(classId!, memberId);
      await loadRoster();
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
    }
  }

  Future<List<dynamic>> searchMembers(String q) => _repo.searchMembers(q);

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
