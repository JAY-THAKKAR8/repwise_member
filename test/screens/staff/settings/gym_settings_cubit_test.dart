import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/settings/gym_settings_cubit.dart';
import 'package:repwise_member/screens/staff/settings/gym_settings_repository.dart';

class MockGymSettingsRepository extends Mock implements GymSettingsRepository {}

void main() {
  late MockGymSettingsRepository repo;
  setUp(() {
    repo = MockGymSettingsRepository();
    registerFallbackValue(<String, dynamic>{});
  });

  blocTest<GymSettingsCubit, GymSettingsState>(
    'load success populates gym',
    setUp: () => when(() => repo.fetchGym(forceRefresh: any(named: 'forceRefresh'))).thenAnswer((_) async => {'name': 'Shiva Fitness'}),
    build: () => GymSettingsCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.gym?['name'], 'Shiva Fitness'),
  );

  blocTest<GymSettingsCubit, GymSettingsState>(
    'save success returns true and clears error',
    setUp: () => when(() => repo.save(any())).thenAnswer((_) async {}),
    build: () => GymSettingsCubit(repo),
    act: (cubit) async {
      final ok = await cubit.save({'name': 'X'});
      expect(ok, true);
    },
    verify: (cubit) {
      expect(cubit.state.error, isNull);
      expect(cubit.state.saving, false);
    },
  );

  blocTest<GymSettingsCubit, GymSettingsState>(
    'save failure returns false and sets error',
    setUp: () => when(() => repo.save(any())).thenThrow(ApiError('validation', 'GSTIN is invalid.')),
    build: () => GymSettingsCubit(repo),
    act: (cubit) async {
      final ok = await cubit.save({'name': 'X'});
      expect(ok, false);
    },
    verify: (cubit) => expect(cubit.state.error, 'GSTIN is invalid.'),
  );
}
