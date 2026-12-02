import 'package:equatable/equatable.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'inventory_repository.dart';

class ProductsState extends Equatable {
  final List<dynamic> items;
  final List<dynamic> categories;
  final String category;
  final String search;
  final bool lowStockOnly;
  final bool loading;
  final bool firstLoad;
  final String? error;
  final String? snackbarError;

  const ProductsState({
    this.items = const [],
    this.categories = const [],
    this.category = '',
    this.search = '',
    this.lowStockOnly = false,
    this.loading = true,
    this.firstLoad = true,
    this.error,
    this.snackbarError,
  });

  ProductsState copyWith({
    List<dynamic>? items,
    List<dynamic>? categories,
    String? category,
    String? search,
    bool? lowStockOnly,
    bool? loading,
    bool? firstLoad,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
  }) {
    return ProductsState(
      items: items ?? this.items,
      categories: categories ?? this.categories,
      category: category ?? this.category,
      search: search ?? this.search,
      lowStockOnly: lowStockOnly ?? this.lowStockOnly,
      loading: loading ?? this.loading,
      firstLoad: firstLoad ?? this.firstLoad,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
    );
  }

  @override
  List<Object?> get props => [items, categories, category, search, lowStockOnly, loading, firstLoad, error, snackbarError];
}

class ProductsCubit extends SafeCubit<ProductsState> {
  final InventoryRepository _repo;
  ProductsCubit(this._repo) : super(const ProductsState());

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final r = await _repo.fetchProducts(category: state.category, search: state.search, lowStock: state.lowStockOnly);
      emit(state.copyWith(items: r.items, categories: r.categories, loading: false, firstLoad: false));
    } on ApiError catch (e) {
      if (state.firstLoad) {
        emit(state.copyWith(error: e.message, loading: false, firstLoad: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false, firstLoad: false));
      }
    }
  }

  void setSearch(String value) {
    if (value == state.search) return;
    emit(state.copyWith(search: value));
    load();
  }

  void setCategory(String value) {
    if (value == state.category) return;
    emit(state.copyWith(category: value));
    load();
  }

  void setLowStockOnly(bool value) {
    if (value == state.lowStockOnly) return;
    emit(state.copyWith(lowStockOnly: value));
    load();
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
