import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/expenses/expenses_cubit.dart';
import 'package:repwise_member/screens/staff/expenses/expenses_repository.dart';

class MockExpensesRepository extends Mock implements ExpensesRepository {}

void main() {
  late MockExpensesRepository repo;
  setUp(() => repo = MockExpensesRepository());

  void stubList(Map<String, dynamic> Function(Invocation) answer) {
    when(() => repo.fetchList(from: any(named: 'from'), to: any(named: 'to'), page: any(named: 'page'))).thenAnswer((i) async => answer(i));
  }

  group('ExpensesCubit.load', () {
    blocTest<ExpensesCubit, ExpensesState>(
      'success populates items/total/byCategory',
      setUp: () {
        stubList((_) => {
              'items': [
                {'_id': '1', 'amount': 5000, 'category': 'rent'},
              ],
              'count': 1,
              'total': 5000,
              'byCategory': {'rent': 5000},
            });
        when(() => repo.fetchCollectedThisMonth()).thenAnswer((_) async => 100000);
      },
      build: () => ExpensesCubit(repo),
      act: (cubit) => cubit.load(),
      verify: (cubit) {
        expect(cubit.state.items.length, 1);
        expect(cubit.state.collected, 100000);
        expect(cubit.state.firstLoad, false);
      },
    );

    blocTest<ExpensesCubit, ExpensesState>(
      'a month with zero expenses is a normal success, not an error — regression guard for the '
      'previously-unreproducible "Expenses screen blank" report (FLUTTER_BUG_TRACKER B-007): a zero-result '
      'period must never be treated as a load failure.',
      setUp: () {
        stubList((_) => {'items': [], 'count': 0, 'total': 0, 'byCategory': {}});
        when(() => repo.fetchCollectedThisMonth()).thenAnswer((_) async => null);
      },
      build: () => ExpensesCubit(repo),
      act: (cubit) => cubit.load(),
      verify: (cubit) {
        expect(cubit.state.items, isEmpty);
        expect(cubit.state.error, isNull);
        expect(cubit.state.firstLoad, false);
        expect(cubit.state.loading, false);
      },
    );

    blocTest<ExpensesCubit, ExpensesState>(
      'first load failure sets blocking error',
      setUp: () => when(() => repo.fetchList(from: any(named: 'from'), to: any(named: 'to'), page: any(named: 'page'))).thenThrow(ApiError('network_error', 'Could not reach the server.')),
      build: () => ExpensesCubit(repo),
      act: (cubit) => cubit.load(),
      verify: (cubit) => expect(cubit.state.error, 'Could not reach the server.'),
    );

    blocTest<ExpensesCubit, ExpensesState>(
      'insights failure never blocks the main load (best-effort "collected" figure)',
      setUp: () {
        stubList((_) => {'items': [], 'count': 0, 'total': 0, 'byCategory': {}});
        when(() => repo.fetchCollectedThisMonth()).thenAnswer((_) async => null);
      },
      build: () => ExpensesCubit(repo),
      act: (cubit) => cubit.load(),
      verify: (cubit) {
        expect(cubit.state.error, isNull);
        expect(cubit.state.collected, isNull);
      },
    );
  });

  group('ExpensesCubit.setDateRange', () {
    blocTest<ExpensesCubit, ExpensesState>(
      'updates from/to and reloads with them',
      setUp: () {
        stubList((_) => {'items': [], 'count': 0, 'total': 0, 'byCategory': {}});
        when(() => repo.fetchCollectedThisMonth()).thenAnswer((_) async => null);
      },
      build: () => ExpensesCubit(repo),
      act: (cubit) => cubit.setDateRange('2026-01-01', '2026-01-31'),
      verify: (cubit) {
        expect(cubit.state.from, '2026-01-01');
        expect(cubit.state.to, '2026-01-31');
        verify(() => repo.fetchList(from: '2026-01-01', to: '2026-01-31', page: 1)).called(1);
      },
    );
  });
}
