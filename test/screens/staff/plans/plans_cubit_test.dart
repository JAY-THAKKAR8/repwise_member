import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/plans/plans_cubit.dart';
import 'package:repwise_member/screens/staff/plans/plans_repository.dart';

class MockPlansRepository extends Mock implements PlansRepository {}

void main() {
  late MockPlansRepository repo;
  setUp(() => repo = MockPlansRepository());

  blocTest<PlansCubit, PlansState>(
    'load success populates items',
    setUp: () => when(() => repo.fetchList()).thenAnswer((_) async => [
          {'_id': '1', 'kind': 'pt'},
        ]),
    build: () => PlansCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.items.length, 1),
  );

  blocTest<PlansCubit, PlansState>(
    'first load failure sets blocking error',
    setUp: () => when(() => repo.fetchList()).thenThrow(ApiError('network_error', 'Could not reach the server.')),
    build: () => PlansCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.error, 'Could not reach the server.'),
  );

  blocTest<PlansCubit, PlansState>(
    'setTab updates tab without re-fetching',
    build: () => PlansCubit(repo),
    act: (cubit) => cubit.setTab(1),
    verify: (cubit) {
      expect(cubit.state.tab, 1);
      verifyNever(() => repo.fetchList());
    },
  );

  blocTest<PlansCubit, PlansState>(
    'delete success reloads the list',
    setUp: () {
      when(() => repo.delete('p1')).thenAnswer((_) async {});
      when(() => repo.fetchList()).thenAnswer((_) async => []);
    },
    build: () => PlansCubit(repo),
    act: (cubit) async {
      final ok = await cubit.delete('p1');
      expect(ok, true);
    },
    verify: (cubit) => verify(() => repo.fetchList()).called(1),
  );

  blocTest<PlansCubit, PlansState>(
    'delete failure sets snackbarError and returns false',
    setUp: () => when(() => repo.delete('p1')).thenThrow(ApiError('conflict', 'Plan already sold.')),
    build: () => PlansCubit(repo),
    act: (cubit) async {
      final ok = await cubit.delete('p1');
      expect(ok, false);
    },
    verify: (cubit) => expect(cubit.state.snackbarError, 'Plan already sold.'),
  );
}
