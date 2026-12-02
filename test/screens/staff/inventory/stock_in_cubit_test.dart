import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/inventory/inventory_repository.dart';
import 'package:repwise_member/screens/staff/inventory/stock_in_cubit.dart';

class MockInventoryRepository extends Mock implements InventoryRepository {}

void main() {
  late MockInventoryRepository repo;
  setUp(() => repo = MockInventoryRepository());

  blocTest<StockInCubit, StockInState>(
    'loadSuppliers populates the supplier dropdown',
    setUp: () => when(() => repo.fetchSuppliers()).thenAnswer((_) async => [
          {'_id': 's1', 'name': 'Acme'},
        ]),
    build: () => StockInCubit(repo, productId: 'p1'),
    act: (cubit) => cubit.loadSuppliers(),
    verify: (cubit) {
      expect(cubit.state.suppliers.length, 1);
      expect(cubit.state.loadingSuppliers, false);
    },
  );

  blocTest<StockInCubit, StockInState>(
    'save with zero quantity sets an error and does not call the repo',
    build: () => StockInCubit(repo, productId: 'p1'),
    act: (cubit) => cubit.save(qtyText: '0', unitCostText: '10'),
    verify: (cubit) {
      expect(cubit.state.error, 'Enter the quantity received');
      verifyNever(() => repo.stockIn(productId: any(named: 'productId'), qty: any(named: 'qty'), unitCostPaise: any(named: 'unitCostPaise'), supplierId: any(named: 'supplierId')));
    },
  );

  blocTest<StockInCubit, StockInState>(
    'save success records stock-in and marks done',
    setUp: () => when(() => repo.stockIn(productId: 'p1', qty: 5, unitCostPaise: 10000, supplierId: '')).thenAnswer((_) async {}),
    build: () => StockInCubit(repo, productId: 'p1'),
    act: (cubit) => cubit.save(qtyText: '5', unitCostText: '100'),
    verify: (cubit) {
      expect(cubit.state.done, true);
      expect(cubit.state.saving, false);
    },
  );

  blocTest<StockInCubit, StockInState>(
    'save failure sets an error',
    setUp: () => when(() => repo.stockIn(productId: 'p1', qty: 5, unitCostPaise: 10000, supplierId: '')).thenThrow(ApiError('error', 'Could not add stock.')),
    build: () => StockInCubit(repo, productId: 'p1'),
    act: (cubit) => cubit.save(qtyText: '5', unitCostText: '100'),
    verify: (cubit) => expect(cubit.state.error, 'Could not add stock.'),
  );
}
