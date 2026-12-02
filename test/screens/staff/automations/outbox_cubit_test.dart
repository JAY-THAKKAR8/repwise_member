import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/automations/automations_repository.dart';
import 'package:repwise_member/screens/staff/automations/outbox_cubit.dart';

class MockAutomationsRepository extends Mock implements AutomationsRepository {}

void main() {
  late MockAutomationsRepository repo;
  setUp(() => repo = MockAutomationsRepository());

  blocTest<OutboxCubit, OutboxState>(
    'load success populates items for the default "ready" status',
    setUp: () => when(() => repo.fetchMessages('ready')).thenAnswer((_) async => [
          {'_id': '1', 'to': '9999999999'},
        ]),
    build: () => OutboxCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.items.length, 1),
  );

  blocTest<OutboxCubit, OutboxState>(
    'load failure sets blocking error',
    setUp: () => when(() => repo.fetchMessages(any())).thenThrow(ApiError('network_error', 'Could not reach the server.')),
    build: () => OutboxCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.error, 'Could not reach the server.'),
  );

  blocTest<OutboxCubit, OutboxState>(
    'setStatus switches status and reloads',
    setUp: () => when(() => repo.fetchMessages(any())).thenAnswer((_) async => []),
    build: () => OutboxCubit(repo),
    act: (cubit) => cubit.setStatus('failed'),
    verify: (cubit) {
      expect(cubit.state.status, 'failed');
      verify(() => repo.fetchMessages('failed')).called(1);
    },
  );

  blocTest<OutboxCubit, OutboxState>(
    'act success reloads the list',
    setUp: () {
      when(() => repo.actOnMessage('m1', 'sent')).thenAnswer((_) async {});
      when(() => repo.fetchMessages(any())).thenAnswer((_) async => []);
    },
    build: () => OutboxCubit(repo),
    act: (cubit) => cubit.act('m1', 'sent'),
    verify: (cubit) => verify(() => repo.fetchMessages(any())).called(1),
  );
}
