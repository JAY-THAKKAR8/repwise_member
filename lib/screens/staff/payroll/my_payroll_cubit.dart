import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'my_payroll_repository.dart';

String currentPeriod() {
  final now = DateTime.now();
  return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
}

class MyPayrollState extends Equatable {
  final String period;
  final Map<String, dynamic>? today;
  final List<dynamic> attendance;
  final Map<String, dynamic>? slip;
  final bool loading;
  final bool firstLoad;
  final bool punching;
  final String? error;
  final String? snackbarError;

  const MyPayrollState({
    required this.period,
    this.today,
    this.attendance = const [],
    this.slip,
    this.loading = true,
    this.firstLoad = true,
    this.punching = false,
    this.error,
    this.snackbarError,
  });

  bool get checkedInToday => today?['checkIn'] != null;
  bool get checkedOutToday => today?['checkOut'] != null;

  MyPayrollState copyWith({
    String? period,
    Map<String, dynamic>? today,
    bool clearToday = false,
    List<dynamic>? attendance,
    Map<String, dynamic>? slip,
    bool? loading,
    bool? firstLoad,
    bool? punching,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
  }) {
    return MyPayrollState(
      period: period ?? this.period,
      today: clearToday ? null : (today ?? this.today),
      attendance: attendance ?? this.attendance,
      slip: slip ?? this.slip,
      loading: loading ?? this.loading,
      firstLoad: firstLoad ?? this.firstLoad,
      punching: punching ?? this.punching,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
    );
  }

  @override
  List<Object?> get props => [period, today, attendance, slip, loading, firstLoad, punching, error, snackbarError];
}

class MyPayrollCubit extends SafeCubit<MyPayrollState> {
  final MyPayrollRepository _repo;
  MyPayrollCubit(this._repo) : super(MyPayrollState(period: currentPeriod()));

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final att = await _repo.fetchAttendance(state.period);
      final slip = await _repo.fetchMySlip(state.period);
      emit(state.copyWith(
        today: (att['today'] as Map?)?.cast<String, dynamic>(),
        clearToday: att['today'] == null,
        attendance: (att['items'] as List?) ?? [],
        slip: slip,
        loading: false,
        firstLoad: false,
      ));
    } on ApiError catch (e) {
      if (state.firstLoad) {
        emit(state.copyWith(error: e.message, loading: false, firstLoad: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false, firstLoad: false));
      }
    }
  }

  void setPeriod(String period) {
    if (period == state.period) return;
    emit(state.copyWith(period: period));
    load();
  }

  Future<void> punchIn() async {
    emit(state.copyWith(punching: true));
    try {
      await _repo.punchIn();
      await load();
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message, punching: false));
    } finally {
      if (!isClosed) emit(state.copyWith(punching: false));
    }
  }

  Future<void> punchOut() async {
    emit(state.copyWith(punching: true));
    try {
      await _repo.punchOut();
      await load();
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message, punching: false));
    } finally {
      if (!isClosed) emit(state.copyWith(punching: false));
    }
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
