import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/inventory/inventory_repository.dart';
import 'package:repwise_member/screens/staff/inventory/sell_cubit.dart';

class MockInventoryRepository extends Mock implements InventoryRepository {}

void main() {
  late MockInventoryRepository repo;
  setUp(() => repo = MockInventoryRepository());

  blocTest<SellCubit, SellState>(
    'searchMembers below 2 chars clears results without calling the repo',
    build: () => SellCubit(repo, productId: 'p1'),
    act: (cubit) => cubit.searchMembers('a'),
    verify: (cubit) {
      expect(cubit.state.memberResults, isEmpty);
      verifyNever(() => repo.searchMembers(any()));
    },
  );

  blocTest<SellCubit, SellState>(
    'searchMembers populates results',
    setUp: () => when(() => repo.searchMembers('ash')).thenAnswer((_) async => [
          {'_id': 'm1', 'name': 'Asha Rao'},
        ]),
    build: () => SellCubit(repo, productId: 'p1'),
    act: (cubit) => cubit.searchMembers('ash'),
    verify: (cubit) => expect(cubit.state.memberResults.length, 1),
  );

  blocTest<SellCubit, SellState>(
    'pickMember sets the member and clears results',
    build: () => SellCubit(repo, productId: 'p1'),
    act: (cubit) => cubit.pickMember({'_id': 'm1', 'name': 'Asha Rao'}),
    verify: (cubit) {
      expect(cubit.state.member?['name'], 'Asha Rao');
      expect(cubit.state.memberResults, isEmpty);
    },
  );

  blocTest<SellCubit, SellState>(
    'save with zero quantity sets an error and does not call the repo',
    build: () => SellCubit(repo, productId: 'p1'),
    act: (cubit) => cubit.save(qtyText: '0', unitPriceText: '100'),
    verify: (cubit) {
      expect(cubit.state.error, 'Enter the quantity');
      verifyNever(() => repo.sell(productId: any(named: 'productId'), qty: any(named: 'qty'), unitPricePaise: any(named: 'unitPricePaise'), memberId: any(named: 'memberId'), method: any(named: 'method')));
    },
  );

  blocTest<SellCubit, SellState>(
    'save success records the sale and marks done',
    setUp: () => when(() => repo.sell(productId: 'p1', qty: 2, unitPricePaise: 15000, memberId: null, method: 'cash')).thenAnswer((_) async {}),
    build: () => SellCubit(repo, productId: 'p1'),
    act: (cubit) => cubit.save(qtyText: '2', unitPriceText: '150'),
    verify: (cubit) {
      expect(cubit.state.done, true);
      expect(cubit.state.saving, false);
    },
  );

  blocTest<SellCubit, SellState>(
    'save failure sets an error (e.g. not enough stock)',
    setUp: () => when(() => repo.sell(productId: 'p1', qty: 2, unitPricePaise: 15000, memberId: null, method: 'cash')).thenThrow(ApiError('bad_request', 'Only 1 left in stock.')),
    build: () => SellCubit(repo, productId: 'p1'),
    act: (cubit) => cubit.save(qtyText: '2', unitPriceText: '150'),
    verify: (cubit) => expect(cubit.state.error, 'Only 1 left in stock.'),
  );
}
