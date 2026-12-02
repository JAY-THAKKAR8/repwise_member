import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/dashboard_cubit.dart';
import 'package:repwise_member/screens/staff/dashboard_repository.dart';
import 'package:repwise_member/screens/staff/staff_session.dart';

class MockDashboardRepository extends Mock implements DashboardRepository {}

void main() {
  late MockDashboardRepository repo;

  setUp(() {
    repo = MockDashboardRepository();
    when(() => repo.fetchChurnRisk()).thenAnswer((_) async => <dynamic>[]);
  });
  tearDown(() => StaffSession.instance.perms = {});

  group('DashboardCubit.load', () {
    blocTest<DashboardCubit, DashboardState>(
      'first load success: loading -> loaded with data',
      setUp: () => when(() => repo.fetchDashboard()).thenAnswer((_) async => {'finance': true, 'collected': {'today': 50000}}),
      build: () => DashboardCubit(repo),
      act: (cubit) => cubit.load(),
      expect: () => [
        isA<DashboardState>().having((s) => s.loading, 'loading', true),
        isA<DashboardState>().having((s) => s.loading, 'loading', false).having((s) => s.data, 'data', isNotNull).having((s) => s.error, 'error', isNull),
      ],
    );

    blocTest<DashboardCubit, DashboardState>(
      'first load failure: sets blocking error (data still null)',
      setUp: () => when(() => repo.fetchDashboard()).thenThrow(ApiError('network_error', 'Could not reach the server.')),
      build: () => DashboardCubit(repo),
      act: (cubit) => cubit.load(),
      verify: (cubit) {
        expect(cubit.state.error, 'Could not reach the server.');
        expect(cubit.state.snackbarError, isNull);
        expect(cubit.state.data, isNull);
      },
    );

    blocTest<DashboardCubit, DashboardState>(
      'later load failure (data already present): sets snackbarError, keeps old data',
      build: () => DashboardCubit(repo),
      act: (cubit) async {
        when(() => repo.fetchDashboard()).thenAnswer((_) async => {'finance': false});
        await cubit.load();
        when(() => repo.fetchDashboard()).thenThrow(ApiError('server_error', 'Something went wrong.'));
        await cubit.load();
      },
      verify: (cubit) {
        expect(cubit.state.snackbarError, 'Something went wrong.');
        expect(cubit.state.error, isNull);
        expect(cubit.state.data, isNotNull, reason: 'old data must survive a later failed reload');
      },
    );
  });

  blocTest<DashboardCubit, DashboardState>(
    'setNeedsTab switches the selected "Needs you today" tab',
    build: () => DashboardCubit(repo),
    act: (cubit) => cubit.setNeedsTab('atRisk'),
    verify: (cubit) => expect(cubit.state.needsTab, 'atRisk'),
  );

  blocTest<DashboardCubit, DashboardState>(
    'load populates churnRisk from the drop-off-risk endpoint',
    setUp: () {
      when(() => repo.fetchDashboard()).thenAnswer((_) async => {'finance': true});
      when(() => repo.fetchChurnRisk()).thenAnswer((_) async => [
            {'_id': 'm1', 'name': 'Priya', 'phone': '9876543210', 'band': 'high', 'reasons': ['Quiet 14 days']},
          ]);
    },
    build: () => DashboardCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.churnRisk.length, 1),
  );

  blocTest<DashboardCubit, DashboardState>(
    'load with billing.collect permission still succeeds (dues prefetch is attempted, swallowed on failure)',
    setUp: () {
      StaffSession.instance.perms = {'billing.collect'};
      when(() => repo.fetchDashboard()).thenAnswer((_) async => {'finance': true});
    },
    build: () => DashboardCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) {
      expect(cubit.state.data, isNotNull);
      expect(cubit.state.error, isNull);
      expect(cubit.state.duesItems, isEmpty);
    },
  );
}
