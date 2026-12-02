import 'package:equatable/equatable.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'inventory_repository.dart';

class ProductFormState extends Equatable {
  final bool saving;
  final String? error;
  final bool done;

  const ProductFormState({this.saving = false, this.error, this.done = false});

  ProductFormState copyWith({bool? saving, String? error, bool clearError = false, bool? done}) {
    return ProductFormState(saving: saving ?? this.saving, error: clearError ? null : (error ?? this.error), done: done ?? this.done);
  }

  @override
  List<Object?> get props => [saving, error, done];
}

class ProductFormCubit extends SafeCubit<ProductFormState> {
  final InventoryRepository _repo;
  final String? productId; // null = create
  ProductFormCubit(this._repo, {this.productId}) : super(const ProductFormState());

  Future<void> save({
    required String name,
    required String category,
    required String sku,
    required String costText,
    required String sellText,
    required String lowStockText,
  }) async {
    if (name.trim().length < 2) {
      emit(state.copyWith(error: 'Enter the product name'));
      return;
    }
    final sellPaise = ((double.tryParse(sellText.trim()) ?? 0) * 100).round();
    if (sellPaise < 1) {
      emit(state.copyWith(error: 'Set a selling price'));
      return;
    }
    final costPaise = ((double.tryParse(costText.trim()) ?? 0) * 100).round();
    final lowStock = int.tryParse(lowStockText.trim()) ?? 0;
    final body = {
      'name': name.trim(),
      'category': category.trim(),
      'sku': sku.trim(),
      'costPrice': costPaise,
      'sellPrice': sellPaise,
      'lowStockThreshold': lowStock,
    };
    emit(state.copyWith(saving: true, clearError: true));
    try {
      if (productId == null) {
        await _repo.createProduct(body);
      } else {
        await _repo.updateProduct(productId!, body);
      }
      emit(state.copyWith(saving: false, done: true));
    } on ApiError catch (e) {
      emit(state.copyWith(saving: false, error: e.message));
    }
  }
}
