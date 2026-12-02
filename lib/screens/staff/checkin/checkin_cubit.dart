import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import '../staff_session.dart';
import 'checkin_repository.dart';

class CheckinState extends Equatable {
  final Map<String, dynamic>? found;
  final String? confirmToken;
  final String? banner;
  final bool bannerIsError;
  final List<dynamic> items;
  final int inside;
  final String? from;
  final String? to;
  final String? error;
  final bool loading;
  final bool submitting;

  const CheckinState({
    this.found,
    this.confirmToken,
    this.banner,
    this.bannerIsError = false,
    this.items = const [],
    this.inside = 0,
    this.from,
    this.to,
    this.error,
    this.loading = true,
    this.submitting = false,
  });

  CheckinState copyWith({
    Map<String, dynamic>? found,
    bool clearFound = false,
    String? confirmToken,
    bool clearConfirmToken = false,
    String? banner,
    bool clearBanner = false,
    bool? bannerIsError,
    List<dynamic>? items,
    int? inside,
    String? from,
    bool clearFrom = false,
    String? to,
    bool clearTo = false,
    String? error,
    bool clearError = false,
    bool? loading,
    bool? submitting,
  }) {
    return CheckinState(
      found: clearFound ? null : (found ?? this.found),
      confirmToken: clearConfirmToken ? null : (confirmToken ?? this.confirmToken),
      banner: clearBanner ? null : (banner ?? this.banner),
      bannerIsError: bannerIsError ?? this.bannerIsError,
      items: items ?? this.items,
      inside: inside ?? this.inside,
      from: clearFrom ? null : (from ?? this.from),
      to: clearTo ? null : (to ?? this.to),
      error: clearError ? null : (error ?? this.error),
      loading: loading ?? this.loading,
      submitting: submitting ?? this.submitting,
    );
  }

  @override
  List<Object?> get props => [found, confirmToken, banner, bannerIsError, items, inside, from, to, error, loading, submitting];
}

class CheckinCubit extends SafeCubit<CheckinState> {
  final CheckinRepository _repo;
  CheckinCubit(this._repo) : super(const CheckinState()) {
    StaffSession.instance.selectedBranchId.addListener(load);
  }

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final r = await _repo.fetchToday(from: state.from, to: state.to);
      emit(state.copyWith(items: (r['items'] as List?) ?? [], inside: (r['inside'] as int?) ?? 0, loading: false));
    } on ApiError catch (e) {
      emit(state.copyWith(error: e.message, loading: false));
    }
  }

  void setDateRange(String? from, String? to) {
    emit(state.copyWith(from: from, clearFrom: from == null, to: to, clearTo: to == null));
    load();
  }

  Future<void> search(String q) async {
    emit(state.copyWith(clearBanner: true, clearConfirmToken: true));
    if (q.trim().isEmpty) {
      emit(state.copyWith(clearFound: true));
      return;
    }
    try {
      final member = await _repo.searchFirstMember(q);
      emit(member != null ? state.copyWith(found: member) : state.copyWith(clearFound: true));
    } on ApiError catch (_) {
      // Silent — matches the original behavior (search-as-you-type shouldn't flash an error).
    }
  }

  Future<void> checkIn() async {
    final member = state.found;
    if (member == null) return;
    emit(state.copyWith(submitting: true));
    try {
      final r = await _repo.checkIn(member['_id'].toString());
      if (r['action'] == 'checkout_confirm') {
        emit(state.copyWith(confirmToken: r['confirmToken'] as String?, banner: '${member['name']} is already inside — tap Check out to close their visit.', bannerIsError: false));
      } else {
        emit(state.copyWith(banner: 'Allowed — plan active, checked in.', bannerIsError: false));
      }
      await load();
    } on ApiError catch (e) {
      emit(state.copyWith(banner: e.message, bannerIsError: true));
    } finally {
      if (!isClosed) emit(state.copyWith(submitting: false));
    }
  }

  Future<void> checkOut() async {
    final token = state.confirmToken;
    if (token == null) return;
    emit(state.copyWith(submitting: true));
    try {
      await _repo.checkOut(token);
      emit(state.copyWith(banner: 'Checked out.', clearConfirmToken: true));
      await load();
    } on ApiError catch (e) {
      emit(state.copyWith(banner: e.message, bannerIsError: true));
    } finally {
      if (!isClosed) emit(state.copyWith(submitting: false));
    }
  }

  @override
  Future<void> close() {
    StaffSession.instance.selectedBranchId.removeListener(load);
    return super.close();
  }
}
