import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/inventory/inventory_repository.dart';
import 'package:repwise_member/screens/staff/inventory/products_cubit.dart';

class MockInventoryRepository extends Mock implements InventoryRepository {}

void main() {
  late MockInventoryRepository repo;
  setUp(() => repo = MockInventoryRepository());

  void stubFetch(Future<({List<dynamic> items, List<dynamic> categories})> Function(Invocation) answer) {
    when(() => repo.fetchProducts(category: any(named: 'category'), search: any(named: 'search'), lowStock: any(named: 'lowStock'))).thenAnswer(answer);
  }

  blocTest<ProductsCubit, ProductsState>(
    'load success populates items and categories',
    setUp: () => stubFetch((_) async => (
          items: [
            {'_id': 'p1', 'name': 'Whey Protein', 'stockQty': 5},
          ],
          categories: ['Supplements'],
        )),
    build: () => ProductsCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) {
      expect(cubit.state.items.length, 1);
      expect(cubit.state.categories, ['Supplements']);
      expect(cubit.state.firstLoad, false);
    },
  );

  blocTest<ProductsCubit, ProductsState>(
    'first load failure sets blocking error',
    setUp: () => when(() => repo.fetchProducts(category: any(named: 'category'), search: any(named: 'search'), lowStock: any(named: 'lowStock'))).thenThrow(ApiError('network_error', 'Could not reach the server.')),
    build: () => ProductsCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.error, 'Could not reach the server.'),
  );

  blocTest<ProductsCubit, ProductsState>(
    'setLowStockOnly(true) reloads filtered by low stock',
    setUp: () => stubFetch((_) async => (items: const [], categories: const [])),
    build: () => ProductsCubit(repo),
    act: (cubit) => cubit.setLowStockOnly(true),
    verify: (cubit) {
      expect(cubit.state.lowStockOnly, true);
      verify(() => repo.fetchProducts(category: '', search: '', lowStock: true)).called(1);
    },
  );
}
