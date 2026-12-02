import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/inventory/inventory_repository.dart';
import 'package:repwise_member/screens/staff/inventory/suppliers_cubit.dart';

class MockInventoryRepository extends Mock implements InventoryRepository {}

void main() {
  late MockInventoryRepository repo;
  setUp(() {
    repo = MockInventoryRepository();
    registerFallbackValue(<String, dynamic>{});
  });

  blocTest<SuppliersCubit, SuppliersState>(
    'load success populates items',
    setUp: () => when(() => repo.fetchSuppliers()).thenAnswer((_) async => [
          {'_id': 's1', 'name': 'Acme Supplements'},
        ]),
    build: () => SuppliersCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.items.length, 1),
  );

  blocTest<SuppliersCubit, SuppliersState>(
    'add with a blank name sets a snackbar error and does not call the repo',
    build: () => SuppliersCubit(repo),
    act: (cubit) async {
      final ok = await cubit.add(name: '', phone: '', notes: '');
      expect(ok, false);
    },
    verify: (cubit) {
      expect(cubit.state.snackbarError, 'Enter the supplier name');
      verifyNever(() => repo.createSupplier(any()));
    },
  );

  blocTest<SuppliersCubit, SuppliersState>(
    'add success creates the supplier and reloads',
    setUp: () {
      when(() => repo.createSupplier(any())).thenAnswer((_) async {});
      when(() => repo.fetchSuppliers()).thenAnswer((_) async => [
            {'_id': 's1', 'name': 'Acme Supplements'},
          ]);
    },
    build: () => SuppliersCubit(repo),
    act: (cubit) async {
      final ok = await cubit.add(name: 'Acme Supplements', phone: '9876543210', notes: '');
      expect(ok, true);
    },
    verify: (cubit) => expect(cubit.state.items.length, 1),
  );

  blocTest<SuppliersCubit, SuppliersState>(
    'remove failure sets a snackbar error',
    setUp: () => when(() => repo.deleteSupplier('s1')).thenThrow(ApiError('conflict', 'Could not remove supplier.')),
    build: () => SuppliersCubit(repo),
    act: (cubit) => cubit.remove('s1'),
    verify: (cubit) => expect(cubit.state.snackbarError, 'Could not remove supplier.'),
  );
}
