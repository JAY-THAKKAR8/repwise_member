import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/forgot_password_cubit.dart';
import 'package:repwise_member/screens/staff/forgot_password_repository.dart';

class MockForgotPasswordRepository extends Mock implements ForgotPasswordRepository {}

void main() {
  late MockForgotPasswordRepository repo;
  setUp(() => repo = MockForgotPasswordRepository());

  blocTest<ForgotPasswordCubit, ForgotPasswordState>(
    'send success flips sent to true',
    seed: () => const ForgotPasswordState(email: 'a@b.com'),
    setUp: () => when(() => repo.sendResetLink('a@b.com')).thenAnswer((_) async {}),
    build: () => ForgotPasswordCubit(repo),
    act: (cubit) => cubit.send(),
    verify: (cubit) => expect(cubit.state.sent, true),
  );

  blocTest<ForgotPasswordCubit, ForgotPasswordState>(
    'send failure sets a blocking error',
    seed: () => const ForgotPasswordState(email: 'a@b.com'),
    setUp: () => when(() => repo.sendResetLink('a@b.com')).thenThrow(ApiError('network_error', 'Could not reach the server.')),
    build: () => ForgotPasswordCubit(repo),
    act: (cubit) => cubit.send(),
    verify: (cubit) {
      expect(cubit.state.sent, false);
      expect(cubit.state.error, 'Could not reach the server.');
    },
  );
}
