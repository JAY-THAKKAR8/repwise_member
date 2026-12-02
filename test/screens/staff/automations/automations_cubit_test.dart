import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/automations/automations_cubit.dart';
import 'package:repwise_member/screens/staff/automations/automations_repository.dart';

class MockAutomationsRepository extends Mock implements AutomationsRepository {}

void main() {
  late MockAutomationsRepository repo;
  setUp(() => repo = MockAutomationsRepository());

  blocTest<AutomationsCubit, AutomationsState>(
    'load success populates rules and whatsappConnected',
    setUp: () => when(() => repo.fetchRules()).thenAnswer((_) async => {
          'rules': [
            {'key': 'dues', 'enabled': true},
          ],
          'whatsappConnected': true,
        }),
    build: () => AutomationsCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) {
      expect(cubit.state.rules.length, 1);
      expect(cubit.state.whatsappConnected, true);
    },
  );

  blocTest<AutomationsCubit, AutomationsState>(
    'runNow surfaces the queued count as a toast',
    setUp: () => when(() => repo.runNow()).thenAnswer((_) async => 3),
    build: () => AutomationsCubit(repo),
    act: (cubit) => cubit.runNow(),
    verify: (cubit) {
      expect(cubit.state.toast, 'Queued 3 message(s)');
      expect(cubit.state.running, false);
    },
  );

  group('AutomationsCubit.toggleRule', () {
    blocTest<AutomationsCubit, AutomationsState>(
      'success flips the rule in place',
      setUp: () {
        when(() => repo.fetchRules()).thenAnswer((_) async => {
              'rules': [
                {'key': 'dues', 'enabled': false},
              ],
              'whatsappConnected': false,
            });
        when(() => repo.toggleRule('dues', true)).thenAnswer((_) async {});
      },
      build: () => AutomationsCubit(repo),
      act: (cubit) async {
        await cubit.load();
        await cubit.toggleRule('dues', true);
      },
      verify: (cubit) => expect((cubit.state.rules.first as Map)['enabled'], true),
    );

    blocTest<AutomationsCubit, AutomationsState>(
      'failure rolls back the toggle and sets snackbarError',
      setUp: () {
        when(() => repo.fetchRules()).thenAnswer((_) async => {
              'rules': [
                {'key': 'dues', 'enabled': false},
              ],
              'whatsappConnected': false,
            });
        when(() => repo.toggleRule('dues', true)).thenThrow(ApiError('server_error', 'Could not update.'));
      },
      build: () => AutomationsCubit(repo),
      act: (cubit) async {
        await cubit.load();
        await cubit.toggleRule('dues', true);
      },
      verify: (cubit) {
        expect((cubit.state.rules.first as Map)['enabled'], false, reason: 'must roll back on failure');
        expect(cubit.state.snackbarError, 'Could not update.');
      },
    );
  });
}
