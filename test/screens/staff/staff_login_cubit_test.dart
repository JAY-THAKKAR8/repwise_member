import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/staff_login_cubit.dart';
import 'package:repwise_member/screens/staff/staff_login_repository.dart';

class MockStaffLoginRepository extends Mock implements StaffLoginRepository {}

void main() {
  late MockStaffLoginRepository repo;
  setUp(() => repo = MockStaffLoginRepository());

  blocTest<LoginCubit, LoginState>(
    'submit success completes the session',
    seed: () => const LoginState(email: 'a@b.com', password: 'pw'),
    setUp: () {
      when(() => repo.login(email: 'a@b.com', password: 'pw', remember: true, code: null)).thenAnswer((_) async => {'token': 'tok'});
      when(() => repo.completeSession('tok')).thenAnswer((_) async {});
    },
    build: () => LoginCubit(repo),
    act: (cubit) => cubit.submit(),
    verify: (cubit) {
      expect(cubit.state.loading, false);
      expect(cubit.state.error, null);
    },
  );

  blocTest<LoginCubit, LoginState>(
    'otp_required sets needsCode without a blocking error',
    seed: () => const LoginState(email: 'a@b.com', password: 'pw'),
    setUp: () => when(() => repo.login(email: 'a@b.com', password: 'pw', remember: true, code: null)).thenThrow(ApiError('otp_required', 'Code required')),
    build: () => LoginCubit(repo),
    act: (cubit) => cubit.submit(),
    verify: (cubit) {
      expect(cubit.state.needsCode, true);
      expect(cubit.state.error, null);
    },
  );

  blocTest<LoginCubit, LoginState>(
    'totp_setup_required saves the setup token and reports the outcome',
    seed: () => const LoginState(email: 'a@b.com', password: 'pw'),
    setUp: () {
      when(() => repo.login(email: 'a@b.com', password: 'pw', remember: true, code: null)).thenThrow(ApiError('totp_setup_required', 'Set up 2FA', {'setupToken': 'setup123'}));
      when(() => repo.saveSetupToken('setup123')).thenAnswer((_) async {});
    },
    build: () => LoginCubit(repo),
    act: (cubit) async => expect(await cubit.submit(), LoginOutcome.totpSetupRequired),
    verify: (_) => verify(() => repo.saveSetupToken('setup123')).called(1),
  );

  blocTest<LoginCubit, LoginState>(
    'generic failure sets a blocking error',
    seed: () => const LoginState(email: 'a@b.com', password: 'wrong'),
    setUp: () => when(() => repo.login(email: 'a@b.com', password: 'wrong', remember: true, code: null)).thenThrow(ApiError('invalid', 'Invalid credentials.')),
    build: () => LoginCubit(repo),
    act: (cubit) => cubit.submit(),
    verify: (cubit) => expect(cubit.state.error, 'Invalid credentials.'),
  );
}
