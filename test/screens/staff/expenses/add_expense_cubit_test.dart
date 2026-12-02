import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/expenses/add_expense_cubit.dart';
import 'package:repwise_member/screens/staff/expenses/add_expense_repository.dart';

class MockAddExpenseRepository extends Mock implements AddExpenseRepository {}

void main() {
  late MockAddExpenseRepository repo;
  setUp(() => repo = MockAddExpenseRepository());

  blocTest<AddExpenseCubit, AddExpenseState>(
    'save rejects an empty/zero amount without calling the repo',
    build: () => AddExpenseCubit(repo, initialCategory: 'other'),
    act: (cubit) => cubit.save(description: 'x', amountText: '0', vendor: '', reference: ''),
    verify: (cubit) {
      expect(cubit.state.error, 'Enter an amount');
      verifyNever(() => repo.create(any()));
    },
  );

  blocTest<AddExpenseCubit, AddExpenseState>(
    'save success sets done',
    setUp: () => when(() => repo.create(any())).thenAnswer((_) async {}),
    build: () => AddExpenseCubit(repo, initialCategory: 'other'),
    act: (cubit) => cubit.save(description: 'Towels', amountText: '500', vendor: 'Vendor', reference: ''),
    verify: (cubit) => expect(cubit.state.done, true),
  );

  blocTest<AddExpenseCubit, AddExpenseState>(
    'save failure sets a blocking error',
    setUp: () => when(() => repo.create(any())).thenThrow(ApiError('invalid', 'Could not save expense.')),
    build: () => AddExpenseCubit(repo, initialCategory: 'other'),
    act: (cubit) => cubit.save(description: 'x', amountText: '500', vendor: '', reference: ''),
    verify: (cubit) => expect(cubit.state.error, 'Could not save expense.'),
  );
}
