import 'package:equatable/equatable.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'inventory_repository.dart';

class SellState extends Equatable {
  final List<dynamic> memberResults;
  final Map<String, dynamic>? member;
  final String method;
  final bool saving;
  final String? error;
  final bool done;

  const SellState({this.memberResults = const [], this.member, this.method = 'cash', this.saving = false, this.error, this.done = false});

  SellState copyWith({
    List<dynamic>? memberResults,
    Map<String, dynamic>? member,
    bool clearMember = false,
    String? method,
    bool? saving,
    String? error,
    bool clearError = false,
    bool? done,
  }) {
    return SellState(
      memberResults: memberResults ?? this.memberResults,
      member: clearMember ? null : (member ?? this.member),
      method: method ?? this.method,
      saving: saving ?? this.saving,
      error: clearError ? null : (error ?? this.error),
      done: done ?? this.done,
    );
  }

  @override
  List<Object?> get props => [memberResults, member, method, saving, error, done];
}

const sellPaymentMethods = ['cash', 'upi', 'card', 'bank'];

class SellCubit extends SafeCubit<SellState> {
  final InventoryRepository _repo;
  final String productId;
  SellCubit(this._repo, {required this.productId}) : super(const SellState());

  Future<void> searchMembers(String q) async {
    if (q.trim().length < 2) {
      emit(state.copyWith(memberResults: []));
      return;
    }
    try {
      final results = await _repo.searchMembers(q);
      emit(state.copyWith(memberResults: results));
    } on ApiError catch (_) {
      // A failed search shouldn't block the sale — the sheet just shows no results.
    }
  }

  void pickMember(Map<String, dynamic> member) => emit(state.copyWith(member: member, memberResults: []));
  void clearMember() => emit(state.copyWith(clearMember: true));
  void setMethod(String value) => emit(state.copyWith(method: value));

  Future<void> save({required String qtyText, required String unitPriceText}) async {
    final qty = int.tryParse(qtyText.trim()) ?? 0;
    if (qty < 1) {
      emit(state.copyWith(error: 'Enter the quantity'));
      return;
    }
    final unitPricePaise = ((double.tryParse(unitPriceText.trim()) ?? 0) * 100).round();
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await _repo.sell(productId: productId, qty: qty, unitPricePaise: unitPricePaise, memberId: state.member?['_id']?.toString(), method: state.method);
      emit(state.copyWith(saving: false, done: true));
    } on ApiError catch (e) {
      emit(state.copyWith(saving: false, error: e.message));
    }
  }
}
