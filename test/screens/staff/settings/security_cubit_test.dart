import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/settings/security_cubit.dart';
import 'package:repwise_member/screens/staff/settings/security_repository.dart';

class MockSecurityRepository extends Mock implements SecurityRepository {}

void main() {
  late MockSecurityRepository repo;
  setUp(() => repo = MockSecurityRepository());

  blocTest<SecurityCubit, SecurityState>(
    'changePassword success returns the new token and sets a success snackbar',
    setUp: () => when(() => repo.changePassword('old', 'new')).thenAnswer((_) async => 'tok123'),
    build: () => SecurityCubit(repo),
    act: (cubit) => cubit.changePassword('old', 'new'),
    verify: (cubit) {
      expect(cubit.state.snackbarSuccess, 'Password changed');
      expect(cubit.state.saving, false);
    },
  );

  blocTest<SecurityCubit, SecurityState>(
    'changePassword failure sets blocking error',
    setUp: () => when(() => repo.changePassword('old', 'wrong')).thenThrow(ApiError('invalid', 'Current password is incorrect.')),
    build: () => SecurityCubit(repo),
    act: (cubit) => cubit.changePassword('old', 'wrong'),
    verify: (cubit) => expect(cubit.state.error, 'Current password is incorrect.'),
  );

  blocTest<SecurityCubit, SecurityState>(
    'disable2fa success sets a success snackbar',
    setUp: () => when(() => repo.disable2fa('pw')).thenAnswer((_) async {}),
    build: () => SecurityCubit(repo),
    act: (cubit) => cubit.disable2fa('pw'),
    verify: (cubit) => expect(cubit.state.snackbarSuccess, 'Two-step sign-in turned off'),
  );

  blocTest<SecurityCubit, SecurityState>(
    'disable2fa failure sets a snackbar error',
    setUp: () => when(() => repo.disable2fa('wrong')).thenThrow(ApiError('invalid', 'Incorrect password.')),
    build: () => SecurityCubit(repo),
    act: (cubit) => cubit.disable2fa('wrong'),
    verify: (cubit) => expect(cubit.state.snackbarError, 'Incorrect password.'),
  );
}
