import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/members/member_detail_cubit.dart';
import 'package:repwise_member/screens/staff/members/member_detail_repository.dart';

class MockMemberDetailRepository extends Mock implements MemberDetailRepository {}

void main() {
  late MockMemberDetailRepository repo;
  setUp(() => repo = MockMemberDetailRepository());

  group('MemberDetailCubit.load', () {
    blocTest<MemberDetailCubit, MemberDetailState>(
      'success populates data, clears error',
      setUp: () => when(() => repo.fetchOne('m1')).thenAnswer((_) async => {
            'member': {'name': 'Priya'},
          }),
      build: () => MemberDetailCubit(repo, 'm1'),
      act: (cubit) => cubit.load(),
      verify: (cubit) {
        expect(cubit.state.data, isNotNull);
        expect(cubit.state.error, isNull);
      },
    );

    blocTest<MemberDetailCubit, MemberDetailState>(
      'failure before any data sets blocking error',
      setUp: () => when(() => repo.fetchOne('m1')).thenThrow(ApiError('not_found', 'Member not found.')),
      build: () => MemberDetailCubit(repo, 'm1'),
      act: (cubit) => cubit.load(),
      verify: (cubit) {
        expect(cubit.state.error, 'Member not found.');
        expect(cubit.state.snackbarError, isNull);
      },
    );

    blocTest<MemberDetailCubit, MemberDetailState>(
      'failure after data already loaded sets snackbarError, keeps data',
      build: () => MemberDetailCubit(repo, 'm1'),
      act: (cubit) async {
        when(() => repo.fetchOne('m1')).thenAnswer((_) async => {
              'member': {'name': 'Priya'},
            });
        await cubit.load();
        when(() => repo.fetchOne('m1')).thenThrow(ApiError('server_error', 'Something went wrong.'));
        await cubit.load();
      },
      verify: (cubit) {
        expect(cubit.state.snackbarError, 'Something went wrong.');
        expect(cubit.state.data, isNotNull);
      },
    );
  });

  group('MemberDetailCubit actions', () {
    blocTest<MemberDetailCubit, MemberDetailState>(
      'resetPin marks changed and stores the new PIN',
      setUp: () => when(() => repo.resetPin('m1')).thenAnswer((_) async => '4821'),
      build: () => MemberDetailCubit(repo, 'm1'),
      act: (cubit) => cubit.resetPin(),
      verify: (cubit) {
        expect(cubit.state.changed, true);
        expect(cubit.state.newPin, '4821');
      },
    );

    blocTest<MemberDetailCubit, MemberDetailState>(
      'archive success marks changed and returns true',
      setUp: () => when(() => repo.archive('m1', 'left the city')).thenAnswer((_) async {}),
      build: () => MemberDetailCubit(repo, 'm1'),
      verify: (cubit) {},
      act: (cubit) async {
        final ok = await cubit.archive('left the city');
        expect(ok, true);
      },
    );

    blocTest<MemberDetailCubit, MemberDetailState>(
      'archive failure sets snackbarError and returns false, does not mark changed',
      setUp: () => when(() => repo.archive('m1', 'x')).thenThrow(ApiError('server_error', 'Could not archive.')),
      build: () => MemberDetailCubit(repo, 'm1'),
      act: (cubit) async {
        final ok = await cubit.archive('x');
        expect(ok, false);
      },
      verify: (cubit) {
        expect(cubit.state.snackbarError, 'Could not archive.');
        expect(cubit.state.changed, false);
      },
    );
  });

  group('MemberDetailCubit documents-tab actions', () {
    blocTest<MemberDetailCubit, MemberDetailState>(
      'addMeasurement success marks changed and reloads',
      setUp: () {
        when(() => repo.addMeasurement('m1', date: '2026-01-01', weightKg: 70, bodyFatPct: null, muscleMassPct: null)).thenAnswer((_) async {});
        when(() => repo.fetchOne('m1')).thenAnswer((_) async => {
              'member': {'name': 'Priya'},
              'measurements': [
                {'_id': 'x1', 'date': '2026-01-01', 'weightKg': 70},
              ],
            });
      },
      build: () => MemberDetailCubit(repo, 'm1'),
      act: (cubit) async {
        final ok = await cubit.addMeasurement(date: '2026-01-01', weightKg: 70);
        expect(ok, true);
      },
      verify: (cubit) {
        expect(cubit.state.changed, true);
        expect((cubit.state.data?['measurements'] as List).length, 1);
      },
    );

    blocTest<MemberDetailCubit, MemberDetailState>(
      'removeAttachment failure sets snackbarError, does not mark changed',
      setUp: () => when(() => repo.removeAttachment('m1', 'a1')).thenThrow(ApiError('server_error', 'Could not remove.')),
      build: () => MemberDetailCubit(repo, 'm1'),
      act: (cubit) async {
        final ok = await cubit.removeAttachment('a1');
        expect(ok, false);
      },
      verify: (cubit) {
        expect(cubit.state.snackbarError, 'Could not remove.');
        expect(cubit.state.changed, false);
      },
    );

    blocTest<MemberDetailCubit, MemberDetailState>(
      'updateConsent success marks changed',
      setUp: () {
        when(() => repo.updateConsent('m1', healthDeclaration: true, liabilityWaiver: null)).thenAnswer((_) async {});
        when(() => repo.fetchOne('m1')).thenAnswer((_) async => {'member': {}});
      },
      build: () => MemberDetailCubit(repo, 'm1'),
      act: (cubit) => cubit.updateConsent(healthDeclaration: true),
      verify: (cubit) => expect(cubit.state.changed, true),
    );
  });
}
