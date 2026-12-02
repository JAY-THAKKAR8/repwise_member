import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/inventory/inventory_repository.dart';
import 'package:repwise_member/screens/staff/inventory/orders_cubit.dart';

class MockInventoryRepository extends Mock implements InventoryRepository {}

void main() {
  late MockInventoryRepository repo;
  setUp(() => repo = MockInventoryRepository());

  blocTest<OrdersCubit, OrdersState>(
    'load success populates items/total',
    setUp: () => when(() => repo.fetchTxns(kind: any(named: 'kind'), page: any(named: 'page'))).thenAnswer((_) async => (
          items: [
            {'_id': 't1', 'productName': 'Whey Protein', 'kind': 'sale'},
          ],
          total: 1,
          page: 1,
          limit: 25,
        )),
    build: () => OrdersCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) {
      expect(cubit.state.items.length, 1);
      expect(cubit.state.total, 1);
    },
  );

  blocTest<OrdersCubit, OrdersState>(
    'first load failure sets blocking error',
    setUp: () => when(() => repo.fetchTxns(kind: any(named: 'kind'), page: any(named: 'page'))).thenThrow(ApiError('network_error', 'Could not reach the server.')),
    build: () => OrdersCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.error, 'Could not reach the server.'),
  );

  blocTest<OrdersCubit, OrdersState>(
    'setKind resets to page 1 and reloads filtered',
    setUp: () => when(() => repo.fetchTxns(kind: any(named: 'kind'), page: any(named: 'page'))).thenAnswer((_) async => (items: const [], total: 0, page: 1, limit: 25)),
    build: () => OrdersCubit(repo),
    act: (cubit) => cubit.setKind('purchase'),
    verify: (cubit) {
      expect(cubit.state.kind, 'purchase');
      verify(() => repo.fetchTxns(kind: 'purchase', page: 1)).called(1);
    },
  );
}
