import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/plans/plan_form_cubit.dart';
import 'package:repwise_member/screens/staff/plans/plan_form_repository.dart';

class MockPlanFormRepository extends Mock implements PlanFormRepository {}

void main() {
  late MockPlanFormRepository repo;
  setUp(() => repo = MockPlanFormRepository());

  blocTest<PlanFormCubit, PlanFormState>(
    'save with no planId creates a new plan',
    setUp: () => when(() => repo.create(any())).thenAnswer((_) async {}),
    build: () => PlanFormCubit(repo),
    act: (cubit) => cubit.save(name: 'Monthly', priceText: '1000', joiningFeeText: '0', monthsText: '1', daysText: '0', sessionsText: '0', maxFreezeText: '0'),
    verify: (cubit) {
      expect(cubit.state.done, true);
      verify(() => repo.create(any())).called(1);
    },
  );

  blocTest<PlanFormCubit, PlanFormState>(
    'save with a planId updates the existing plan',
    build: () => PlanFormCubit(repo, planId: 'p1'),
    setUp: () => when(() => repo.update('p1', any())).thenAnswer((_) async {}),
    act: (cubit) => cubit.save(name: 'Monthly', priceText: '1000', joiningFeeText: '0', monthsText: '1', daysText: '0', sessionsText: '0', maxFreezeText: '0'),
    verify: (cubit) => verify(() => repo.update('p1', any())).called(1),
  );

  blocTest<PlanFormCubit, PlanFormState>(
    'save failure sets a blocking error',
    setUp: () => when(() => repo.create(any())).thenThrow(ApiError('invalid', 'Could not save plan.')),
    build: () => PlanFormCubit(repo),
    act: (cubit) => cubit.save(name: 'x', priceText: '0', joiningFeeText: '0', monthsText: '1', daysText: '0', sessionsText: '0', maxFreezeText: '0'),
    verify: (cubit) => expect(cubit.state.error, 'Could not save plan.'),
  );
}
