import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/members_cubit.dart';
import 'package:repwise_member/screens/staff/members_repository.dart';

class MockMembersRepository extends Mock implements MembersRepository {}

void main() {
  late MockMembersRepository repo;
  setUp(() => repo = MockMembersRepository());

  void stubList(Map<String, dynamic> Function(Invocation) answer) {
    when(() => repo.fetchList(
          q: any(named: 'q'),
          status: any(named: 'status'),
          sort: any(named: 'sort'),
          from: any(named: 'from'),
          to: any(named: 'to'),
          page: any(named: 'page'),
        )).thenAnswer((i) async => answer(i));
  }

  group('MembersCubit.load', () {
    blocTest<MembersCubit, MembersState>(
      'first load success populates items/counts/total',
      setUp: () => stubList((_) => {
            'items': [
              {'_id': '1', 'name': 'A'},
            ],
            'counts': {'active': 1},
            'total': 1,
          }),
      build: () => MembersCubit(repo),
      act: (cubit) => cubit.load(),
      verify: (cubit) {
        expect(cubit.state.items.length, 1);
        expect(cubit.state.total, 1);
        expect(cubit.state.firstLoad, false);
        expect(cubit.state.error, isNull);
      },
    );

    blocTest<MembersCubit, MembersState>(
      'first load failure sets blocking error',
      setUp: () => when(() => repo.fetchList(q: any(named: 'q'), status: any(named: 'status'), sort: any(named: 'sort'), from: any(named: 'from'), to: any(named: 'to'), page: any(named: 'page')))
          .thenThrow(ApiError('network_error', 'Could not reach the server.')),
      build: () => MembersCubit(repo),
      act: (cubit) => cubit.load(),
      verify: (cubit) {
        expect(cubit.state.error, 'Could not reach the server.');
        expect(cubit.state.snackbarError, isNull);
      },
    );
  });

  group('MembersCubit filters', () {
    setUp(() => stubList((_) => {'items': [], 'counts': {}, 'total': 0}));

    blocTest<MembersCubit, MembersState>(
      'setStatus updates status and reloads',
      build: () => MembersCubit(repo),
      act: (cubit) => cubit.setStatus('archived'),
      verify: (cubit) {
        verify(() => repo.fetchList(q: any(named: 'q'), status: 'archived', sort: any(named: 'sort'), from: any(named: 'from'), to: any(named: 'to'), page: 1)).called(1);
        expect(cubit.state.status, 'archived');
      },
    );

    blocTest<MembersCubit, MembersState>(
      'setSort updates sort and reloads',
      build: () => MembersCubit(repo),
      act: (cubit) => cubit.setSort('due'),
      verify: (cubit) {
        verify(() => repo.fetchList(q: any(named: 'q'), status: any(named: 'status'), sort: 'due', from: any(named: 'from'), to: any(named: 'to'), page: 1)).called(1);
      },
    );

    blocTest<MembersCubit, MembersState>(
      'setJoinRange sets from/to and reloads',
      build: () => MembersCubit(repo),
      act: (cubit) => cubit.setJoinRange('2026-01-01', '2026-01-31'),
      verify: (cubit) {
        expect(cubit.state.joinFrom, '2026-01-01');
        expect(cubit.state.joinTo, '2026-01-31');
      },
    );
  });

  group('MembersCubit selection', () {
    setUp(() => stubList((_) => {'items': [], 'counts': {}, 'total': 0}));

    blocTest<MembersCubit, MembersState>(
      'toggleSelecting flips mode and clears selection',
      build: () => MembersCubit(repo),
      act: (cubit) {
        cubit.toggleSelecting();
        cubit.toggleSelected('m1');
        cubit.toggleSelecting();
      },
      verify: (cubit) {
        expect(cubit.state.selecting, false);
        expect(cubit.state.selected, isEmpty);
      },
    );

    blocTest<MembersCubit, MembersState>(
      'toggleSelected adds then removes an id',
      build: () => MembersCubit(repo),
      act: (cubit) {
        cubit.toggleSelected('m1');
        cubit.toggleSelected('m1');
      },
      expect: () => [
        isA<MembersState>().having((s) => s.selected, 'selected', {'m1'}),
        isA<MembersState>().having((s) => s.selected, 'selected', <String>{}),
      ],
    );

    blocTest<MembersCubit, MembersState>(
      'bulkArchive clears selection and reloads on success',
      setUp: () => when(() => repo.archiveBulk(any(), any(), any())).thenAnswer((_) async {}),
      build: () => MembersCubit(repo),
      act: (cubit) async {
        cubit.toggleSelected('m1');
        await cubit.bulkArchive(true, 'cleanup');
      },
      verify: (cubit) {
        expect(cubit.state.selecting, false);
        expect(cubit.state.selected, isEmpty);
        verify(() => repo.archiveBulk(['m1'], true, 'cleanup')).called(1);
      },
    );

    blocTest<MembersCubit, MembersState>(
      'bulkDelete surfaces a toast with the deleted count',
      setUp: () => when(() => repo.deleteBulk(any(), any())).thenAnswer((_) async => 2),
      build: () => MembersCubit(repo),
      act: (cubit) async {
        cubit.toggleSelected('m1');
        cubit.toggleSelected('m2');
        await cubit.bulkDelete('no longer a member');
      },
      verify: (cubit) {
        expect(cubit.state.toast, 'Deleted 2 member(s).');
      },
    );
  });
}
