import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/leads/leads_cubit.dart';
import 'package:repwise_member/screens/staff/leads/leads_repository.dart';

class MockLeadsRepository extends Mock implements LeadsRepository {}

void main() {
  late MockLeadsRepository repo;
  setUp(() => repo = MockLeadsRepository());

  group('LeadsCubit.load', () {
    blocTest<LeadsCubit, LeadsState>(
      'success populates items and referrals',
      setUp: () {
        when(() => repo.fetchList(q: any(named: 'q'), from: any(named: 'from'), to: any(named: 'to'))).thenAnswer((_) async => [
              {'_id': '1', 'name': 'A', 'stage': 'new'},
            ]);
        when(() => repo.fetchReferrals()).thenAnswer((_) async => []);
      },
      build: () => LeadsCubit(repo),
      act: (cubit) => cubit.load(),
      verify: (cubit) {
        expect(cubit.state.items.length, 1);
        expect(cubit.state.firstLoad, false);
      },
    );

    blocTest<LeadsCubit, LeadsState>(
      'first load failure sets blocking error',
      setUp: () => when(() => repo.fetchList(q: any(named: 'q'), from: any(named: 'from'), to: any(named: 'to'))).thenThrow(ApiError('network_error', 'Could not reach the server.')),
      build: () => LeadsCubit(repo),
      act: (cubit) => cubit.load(),
      verify: (cubit) => expect(cubit.state.error, 'Could not reach the server.'),
    );
  });

  group('LeadsCubit.moveStage', () {
    blocTest<LeadsCubit, LeadsState>(
      'success updates the lead stage in place (new map instance)',
      setUp: () {
        when(() => repo.fetchList(q: any(named: 'q'), from: any(named: 'from'), to: any(named: 'to'))).thenAnswer((_) async => [
              {'_id': 'L1', 'name': 'A', 'stage': 'new'},
            ]);
        when(() => repo.fetchReferrals()).thenAnswer((_) async => []);
        when(() => repo.updateStage('L1', 'contacted')).thenAnswer((_) async {});
      },
      build: () => LeadsCubit(repo),
      act: (cubit) async {
        await cubit.load();
        await cubit.moveStage('L1', 'contacted');
      },
      verify: (cubit) {
        expect((cubit.state.items.first as Map)['stage'], 'contacted');
        expect(cubit.state.snackbarError, isNull);
      },
    );

    blocTest<LeadsCubit, LeadsState>(
      'failure rolls back to the previous stage and sets snackbarError',
      setUp: () {
        when(() => repo.fetchList(q: any(named: 'q'), from: any(named: 'from'), to: any(named: 'to'))).thenAnswer((_) async => [
              {'_id': 'L1', 'name': 'A', 'stage': 'new'},
            ]);
        when(() => repo.fetchReferrals()).thenAnswer((_) async => []);
        when(() => repo.updateStage('L1', 'contacted')).thenThrow(ApiError('server_error', 'Could not move lead.'));
      },
      build: () => LeadsCubit(repo),
      act: (cubit) async {
        await cubit.load();
        await cubit.moveStage('L1', 'contacted');
      },
      verify: (cubit) {
        expect((cubit.state.items.first as Map)['stage'], 'new', reason: 'must roll back on failure');
        expect(cubit.state.snackbarError, 'Could not move lead.');
      },
    );

    blocTest<LeadsCubit, LeadsState>(
      'unknown lead id is a no-op',
      build: () => LeadsCubit(repo),
      act: (cubit) => cubit.moveStage('missing', 'contacted'),
      expect: () => [],
      verify: (cubit) => verifyNever(() => repo.updateStage(any(), any())),
    );
  });

  group('LeadsCubit.setFilter', () {
    blocTest<LeadsCubit, LeadsState>(
      'updates filter without re-fetching',
      build: () => LeadsCubit(repo),
      act: (cubit) => cubit.setFilter('won'),
      verify: (cubit) {
        expect(cubit.state.filter, 'won');
        verifyNever(() => repo.fetchList(q: any(named: 'q'), from: any(named: 'from'), to: any(named: 'to')));
      },
    );
  });
}
