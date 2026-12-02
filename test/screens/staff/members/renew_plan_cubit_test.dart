import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/members/renew_plan_cubit.dart';
import 'package:repwise_member/screens/staff/members/renew_plan_repository.dart';

class MockRenewPlanRepository extends Mock implements RenewPlanRepository {}

void main() {
  late MockRenewPlanRepository repo;
  setUp(() => repo = MockRenewPlanRepository());

  blocTest<RenewPlanCubit, RenewPlanState>(
    'save without a plan sets a blocking error',
    build: () => RenewPlanCubit(repo, 'm1'),
    act: (cubit) => cubit.save(discountText: '0', paymentText: ''),
    verify: (cubit) => expect(cubit.state.error, 'Choose a plan'),
  );

  blocTest<RenewPlanCubit, RenewPlanState>(
    'save with a plan sends the renewal and sets done',
    seed: () => const RenewPlanState(planId: 'p1'),
    setUp: () => when(() => repo.renew('m1', any())).thenAnswer((_) async {}),
    build: () => RenewPlanCubit(repo, 'm1'),
    act: (cubit) => cubit.save(discountText: '0', paymentText: '500'),
    verify: (cubit) => expect(cubit.state.done, true),
  );

  blocTest<RenewPlanCubit, RenewPlanState>(
    'save failure sets a blocking error',
    seed: () => const RenewPlanState(planId: 'p1'),
    setUp: () => when(() => repo.renew('m1', any())).thenThrow(ApiError('invalid', 'Could not renew.')),
    build: () => RenewPlanCubit(repo, 'm1'),
    act: (cubit) => cubit.save(discountText: '0', paymentText: ''),
    verify: (cubit) => expect(cubit.state.error, 'Could not renew.'),
  );
}
