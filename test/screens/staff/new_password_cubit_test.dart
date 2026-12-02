import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/new_password_cubit.dart';
import 'package:repwise_member/screens/staff/new_password_repository.dart';

class MockNewPasswordRepository extends Mock implements NewPasswordRepository {}

void main() {
  late MockNewPasswordRepository repo;
  setUp(() => repo = MockNewPasswordRepository());

  blocTest<NewPasswordCubit, NewPasswordState>(
    'submit success flips done to true',
    seed: () => const NewPasswordState(token: 'a-very-long-reset-token-value', password: 'newpassword1'),
    setUp: () => when(() => repo.reset(token: 'a-very-long-reset-token-value', password: 'newpassword1')).thenAnswer((_) async {}),
    build: () => NewPasswordCubit(repo),
    act: (cubit) => cubit.submit(),
    verify: (cubit) => expect(cubit.state.done, true),
  );

  blocTest<NewPasswordCubit, NewPasswordState>(
    'submit failure sets a blocking error',
    seed: () => const NewPasswordState(token: 'a-very-long-reset-token-value', password: 'newpassword1'),
    setUp: () => when(() => repo.reset(token: 'a-very-long-reset-token-value', password: 'newpassword1')).thenThrow(ApiError('invalid', 'That reset code has expired.')),
    build: () => NewPasswordCubit(repo),
    act: (cubit) => cubit.submit(),
    verify: (cubit) => expect(cubit.state.error, 'That reset code has expired.'),
  );
}
