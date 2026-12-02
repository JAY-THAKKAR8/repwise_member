import 'package:equatable/equatable.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'inventory_repository.dart';

class StockInState extends Equatable {
  final List<dynamic> suppliers;
  final String supplierId;
  final bool loadingSuppliers;
  final bool saving;
  final String? error;
  final bool done;

  const StockInState({this.suppliers = const [], this.supplierId = '', this.loadingSuppliers = true, this.saving = false, this.error, this.done = false});

  StockInState copyWith({List<dynamic>? suppliers, String? supplierId, bool? loadingSuppliers, bool? saving, String? error, bool clearError = false, bool? done}) {
    return StockInState(
      suppliers: suppliers ?? this.suppliers,
      supplierId: supplierId ?? this.supplierId,
      loadingSuppliers: loadingSuppliers ?? this.loadingSuppliers,
      saving: saving ?? this.saving,
      error: clearError ? null : (error ?? this.error),
      done: done ?? this.done,
    );
  }

  @override
  List<Object?> get props => [suppliers, supplierId, loadingSuppliers, saving, error, done];
}

class StockInCubit extends SafeCubit<StockInState> {
  final InventoryRepository _repo;
  final String productId;
  StockInCubit(this._repo, {required this.productId}) : super(const StockInState());

  Future<void> loadSuppliers() async {
    try {
      final suppliers = await _repo.fetchSuppliers();
      emit(state.copyWith(suppliers: suppliers, loadingSuppliers: false));
    } on ApiError catch (_) {
      emit(state.copyWith(loadingSuppliers: false));
    }
  }

  void setSupplier(String id) => emit(state.copyWith(supplierId: id));

  Future<void> save({required String qtyText, required String unitCostText}) async {
    final qty = int.tryParse(qtyText.trim()) ?? 0;
    if (qty < 1) {
      emit(state.copyWith(error: 'Enter the quantity received'));
      return;
    }
    final unitCostPaise = ((double.tryParse(unitCostText.trim()) ?? 0) * 100).round();
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await _repo.stockIn(productId: productId, qty: qty, unitCostPaise: unitCostPaise, supplierId: state.supplierId);
      emit(state.copyWith(saving: false, done: true));
    } on ApiError catch (e) {
      emit(state.copyWith(saving: false, error: e.message));
    }
  }
}
