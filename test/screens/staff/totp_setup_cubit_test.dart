import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/totp_setup_cubit.dart';
import 'package:repwise_member/screens/staff/totp_setup_repository.dart';

class MockTotpSetupRepository extends Mock implements TotpSetupRepository {}

void main() {
  late MockTotpSetupRepository repo;
  setUp(() => repo = MockTotpSetupRepository());

  blocTest<TotpSetupCubit, TotpSetupState>(
    'loadSecret populates the secret',
    setUp: () => when(() => repo.fetchSecret()).thenAnswer((_) async => 'ABCD1234'),
    build: () => TotpSetupCubit(repo),
    act: (cubit) => cubit.loadSecret(),
    verify: (cubit) => expect(cubit.state.secret, 'ABCD1234'),
  );

  blocTest<TotpSetupCubit, TotpSetupState>(
    'enable success sets enabled',
    seed: () => const TotpSetupState(code: '123456'),
    setUp: () => when(() => repo.enable('123456')).thenAnswer((_) async {}),
    build: () => TotpSetupCubit(repo),
    act: (cubit) => cubit.enable(),
    verify: (cubit) => expect(cubit.state.enabled, true),
  );

  blocTest<TotpSetupCubit, TotpSetupState>(
    'enable failure sets a blocking error',
    seed: () => const TotpSetupState(code: '000000'),
    setUp: () => when(() => repo.enable('000000')).thenThrow(ApiError('invalid', 'That code is incorrect.')),
    build: () => TotpSetupCubit(repo),
    act: (cubit) => cubit.enable(),
    verify: (cubit) {
      expect(cubit.state.enabled, false);
      expect(cubit.state.error, 'That code is incorrect.');
    },
  );
}
