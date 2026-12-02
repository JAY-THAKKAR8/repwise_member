import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/checkin/checkin_cubit.dart';
import 'package:repwise_member/screens/staff/checkin/checkin_repository.dart';

class MockCheckinRepository extends Mock implements CheckinRepository {}

void main() {
  late MockCheckinRepository repo;
  setUp(() => repo = MockCheckinRepository());

  blocTest<CheckinCubit, CheckinState>(
    'load success populates items/inside',
    setUp: () => when(() => repo.fetchToday(from: any(named: 'from'), to: any(named: 'to'))).thenAnswer((_) async => {
          'items': [
            {'_id': '1'},
          ],
          'inside': 3,
        }),
    build: () => CheckinCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) {
      expect(cubit.state.items.length, 1);
      expect(cubit.state.inside, 3);
    },
  );

  group('CheckinCubit.search', () {
    blocTest<CheckinCubit, CheckinState>(
      'empty query clears found without calling the repo',
      build: () => CheckinCubit(repo),
      act: (cubit) => cubit.search('  '),
      verify: (cubit) {
        expect(cubit.state.found, isNull);
        verifyNever(() => repo.searchFirstMember(any()));
      },
    );

    blocTest<CheckinCubit, CheckinState>(
      'finds a member and clears any previous banner/confirmToken',
      setUp: () => when(() => repo.searchFirstMember('priya')).thenAnswer((_) async => {'_id': 'm1', 'name': 'Priya'}),
      build: () => CheckinCubit(repo),
      act: (cubit) => cubit.search('priya'),
      verify: (cubit) {
        expect(cubit.state.found?['name'], 'Priya');
        expect(cubit.state.banner, isNull);
      },
    );
  });

  group('CheckinCubit.checkIn', () {
    blocTest<CheckinCubit, CheckinState>(
      'normal allow sets a success banner and reloads',
      setUp: () {
        when(() => repo.checkIn('m1')).thenAnswer((_) async => {'action': 'allowed'});
        when(() => repo.fetchToday(from: any(named: 'from'), to: any(named: 'to'))).thenAnswer((_) async => {'items': [], 'inside': 1});
      },
      build: () => CheckinCubit(repo),
      act: (cubit) async {
        when(() => repo.searchFirstMember('priya')).thenAnswer((_) async => {'_id': 'm1', 'name': 'Priya'});
        await cubit.search('priya');
        await cubit.checkIn();
      },
      verify: (cubit) {
        expect(cubit.state.banner, 'Allowed — plan active, checked in.');
        expect(cubit.state.bannerIsError, false);
        expect(cubit.state.submitting, false);
      },
    );

    blocTest<CheckinCubit, CheckinState>(
      'already-inside response surfaces a confirmToken instead',
      setUp: () {
        when(() => repo.checkIn('m1')).thenAnswer((_) async => {'action': 'checkout_confirm', 'confirmToken': 'tok123'});
        when(() => repo.fetchToday(from: any(named: 'from'), to: any(named: 'to'))).thenAnswer((_) async => {'items': [], 'inside': 1});
      },
      build: () => CheckinCubit(repo),
      act: (cubit) async {
        when(() => repo.searchFirstMember('priya')).thenAnswer((_) async => {'_id': 'm1', 'name': 'Priya'});
        await cubit.search('priya');
        await cubit.checkIn();
      },
      verify: (cubit) {
        expect(cubit.state.confirmToken, 'tok123');
        expect(cubit.state.bannerIsError, false);
      },
    );

    blocTest<CheckinCubit, CheckinState>(
      'failure sets an error banner, not a blocking error',
      setUp: () => when(() => repo.checkIn('m1')).thenThrow(ApiError('blocked', 'Plan expired.')),
      build: () => CheckinCubit(repo),
      act: (cubit) async {
        when(() => repo.searchFirstMember('priya')).thenAnswer((_) async => {'_id': 'm1', 'name': 'Priya'});
        await cubit.search('priya');
        await cubit.checkIn();
      },
      verify: (cubit) {
        expect(cubit.state.banner, 'Plan expired.');
        expect(cubit.state.bannerIsError, true);
        expect(cubit.state.error, isNull);
      },
    );
  });

  blocTest<CheckinCubit, CheckinState>(
    'checkOut with no confirmToken is a no-op',
    build: () => CheckinCubit(repo),
    act: (cubit) => cubit.checkOut(),
    verify: (cubit) => verifyNever(() => repo.checkOut(any())),
  );
}
