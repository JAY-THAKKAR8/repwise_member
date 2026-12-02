import 'package:equatable/equatable.dart';
import '../../../core/api_error.dart';
import '../../../core/app_config.dart';
import '../../../core/safe_cubit.dart';
import '../../../core/share_links.dart';
import '../../../format.dart';
import '../settings/gym_settings_repository.dart';
import '../staff_session.dart';
import 'dues_repository.dart';

class DuesState extends Equatable {
  final List<dynamic> items;
  final int totalDue;
  final int count;
  final bool loading;
  final bool loadingMore;
  final bool firstLoad;
  final String? error;
  final String? snackbarError;
  final Map<String, dynamic> gym;

  const DuesState({this.items = const [], this.totalDue = 0, this.count = 0, this.loading = true, this.loadingMore = false, this.firstLoad = true, this.error, this.snackbarError, this.gym = const {}});

  bool get hasMore => items.length < count;

  DuesState copyWith({
    List<dynamic>? items,
    int? totalDue,
    int? count,
    bool? loading,
    bool? loadingMore,
    bool? firstLoad,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
    Map<String, dynamic>? gym,
  }) {
    return DuesState(
      items: items ?? this.items,
      totalDue: totalDue ?? this.totalDue,
      count: count ?? this.count,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      firstLoad: firstLoad ?? this.firstLoad,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
      gym: gym ?? this.gym,
    );
  }

  @override
  List<Object?> get props => [items, totalDue, count, loading, loadingMore, firstLoad, error, snackbarError, gym];
}

class DuesCubit extends SafeCubit<DuesState> {
  final DuesRepository _repo;
  final GymSettingsRepository _gymRepo = const GymSettingsRepository();
  DuesCubit(this._repo) : super(const DuesState()) {
    StaffSession.instance.selectedBranchId.addListener(load);
  }

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final r = await _repo.fetchList(page: 1);
      final gym = state.gym.isEmpty ? await _gymRepo.fetchGym().catchError((_) => <String, dynamic>{}) : state.gym;
      emit(state.copyWith(
        items: (r['items'] as List?) ?? [],
        totalDue: (r['total'] as num?)?.toInt() ?? 0,
        count: (r['count'] as num?)?.toInt() ?? 0,
        loading: false,
        firstLoad: false,
        gym: gym,
      ));
    } on ApiError catch (e) {
      if (state.firstLoad) {
        emit(state.copyWith(error: e.message, loading: false, firstLoad: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false, firstLoad: false));
      }
    }
  }

  Future<void> loadMore() async {
    if (state.loadingMore || state.loading || !state.hasMore) return;
    emit(state.copyWith(loadingMore: true));
    try {
      final nextPage = (state.items.length ~/ duesPageSize) + 1;
      final r = await _repo.fetchList(page: nextPage);
      emit(state.copyWith(items: [...state.items, ...((r['items'] as List?) ?? [])], loadingMore: false));
    } on ApiError catch (_) {
      emit(state.copyWith(loadingMore: false));
    }
  }

  /// Returns the wa.me link to open, or null on failure (snackbar already set).
  Future<String?> buildReminderLink(Map<String, dynamic> member) async {
    final name = (member['name'] ?? '').toString();
    final phone = (member['phone'] ?? '').toString();
    final due = ((member['due'] ?? 0) as num).toInt();
    final firstName = name.split(' ').first;
    final upiId = state.gym['upiId']?.toString() ?? '';
    final gymName = state.gym['name']?.toString() ?? '';
    if (upiId.isEmpty) {
      return waLink(phone, 'Hi $firstName, a balance of ${inr(due / 100)} is pending at the gym. You can pay by UPI or at the front desk. Thank you!');
    }
    try {
      final token = await _repo.createPayLink(member['_id'].toString(), due, '$gymName dues');
      return waLink(phone, 'Hi $firstName, a balance of ${inr(due / 100)} is pending at $gymName. Tap to pay with any UPI app: ${AppConfig.webAppUrl}/pay?t=$token');
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
      return null;
    }
  }

  @override
  Future<void> close() {
    StaffSession.instance.selectedBranchId.removeListener(load);
    return super.close();
  }
}
