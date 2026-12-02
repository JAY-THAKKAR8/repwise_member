import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/member_login_cubit.dart';
import 'package:repwise_member/screens/member_login_repository.dart';

class MockMemberLoginRepository extends Mock implements MemberLoginRepository {}

void main() {
  late MockMemberLoginRepository repo;
  setUp(() => repo = MockMemberLoginRepository());

  blocTest<MemberLoginCubit, MemberLoginState>(
    'loadLastRole switches to staff when that was the last-used role',
    setUp: () => when(() => repo.readLastRole()).thenAnswer((_) async => 'staff'),
    build: () => MemberLoginCubit(repo),
    act: (cubit) => cubit.loadLastRole(),
    verify: (cubit) => expect(cubit.state.role, Role.staff),
  );

  blocTest<MemberLoginCubit, MemberLoginState>(
    'submitPhone with one matching gym skips straight to the pin step',
    seed: () => const MemberLoginState(phone: '9876543210'),
    setUp: () => when(() => repo.resolveGym('9876543210')).thenAnswer((_) async => [GymOption(gymId: 'g1', name: 'Main', city: 'Pune')]),
    build: () => MemberLoginCubit(repo),
    act: (cubit) => cubit.submitPhone(),
    verify: (cubit) {
      expect(cubit.state.step, LoginStep.pin);
      expect(cubit.state.gymId, 'g1');
    },
  );

  blocTest<MemberLoginCubit, MemberLoginState>(
    'submitPhone with multiple gyms goes to the gym-pick step',
    seed: () => const MemberLoginState(phone: '9876543210'),
    setUp: () => when(() => repo.resolveGym('9876543210')).thenAnswer((_) async => [GymOption(gymId: 'g1', name: 'Main', city: 'Pune'), GymOption(gymId: 'g2', name: 'Annex', city: 'Pune')]),
    build: () => MemberLoginCubit(repo),
    act: (cubit) => cubit.submitPhone(),
    verify: (cubit) => expect(cubit.state.step, LoginStep.gymPick),
  );

  blocTest<MemberLoginCubit, MemberLoginState>(
    'submitPhone with no gyms sets a blocking error',
    seed: () => const MemberLoginState(phone: '9876543210'),
    setUp: () => when(() => repo.resolveGym('9876543210')).thenAnswer((_) async => []),
    build: () => MemberLoginCubit(repo),
    act: (cubit) => cubit.submitPhone(),
    verify: (cubit) => expect(cubit.state.error, isNotNull),
  );

  blocTest<MemberLoginCubit, MemberLoginState>(
    'submitPin rate_limited clears the pin',
    seed: () => const MemberLoginState(phone: '9876543210', gymId: 'g1', pin: '1234'),
    setUp: () => when(() => repo.login(phone: '9876543210', gymId: 'g1', pin: '1234')).thenThrow(ApiError('rate_limited', 'Too many attempts.')),
    build: () => MemberLoginCubit(repo),
    act: (cubit) async => expect(await cubit.submitPin(), SubmitPinOutcome.rateLimited),
    verify: (cubit) => expect(cubit.state.pin, ''),
  );

  blocTest<MemberLoginCubit, MemberLoginState>(
    'submitPin success saves the member role',
    seed: () => const MemberLoginState(phone: '9876543210', gymId: 'g1', pin: '1234'),
    setUp: () {
      when(() => repo.login(phone: '9876543210', gymId: 'g1', pin: '1234')).thenAnswer((_) async {});
      when(() => repo.saveLastRole('member')).thenAnswer((_) async {});
    },
    build: () => MemberLoginCubit(repo),
    act: (cubit) async => expect(await cubit.submitPin(), SubmitPinOutcome.success),
    verify: (_) => verify(() => repo.saveLastRole('member')).called(1),
  );
}
