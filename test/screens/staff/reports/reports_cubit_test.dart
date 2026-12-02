import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/reports/reports_cubit.dart';
import 'package:repwise_member/screens/staff/reports/reports_repository.dart';

class MockReportsRepository extends Mock implements ReportsRepository {}

void main() {
  late MockReportsRepository repo;
  setUp(() => repo = MockReportsRepository());

  blocTest<ReportsCubit, ReportsState>(
    'load success populates data using the default range (30 days)',
    setUp: () => when(() => repo.fetchReports(30, allBranches: false)).thenAnswer((_) async => {'totalRevenue': 100}),
    build: () => ReportsCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) {
      expect(cubit.state.data, isNotNull);
      expect(cubit.state.firstLoad, false);
    },
  );

  blocTest<ReportsCubit, ReportsState>(
    'first load failure sets blocking error',
    setUp: () => when(() => repo.fetchReports(any(), allBranches: any(named: 'allBranches'))).thenThrow(ApiError('network_error', 'Could not reach the server.')),
    build: () => ReportsCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.error, 'Could not reach the server.'),
  );

  blocTest<ReportsCubit, ReportsState>(
    'setRangeTab(2) switches to the 365-day range and reloads',
    setUp: () => when(() => repo.fetchReports(any(), allBranches: any(named: 'allBranches'))).thenAnswer((_) async => {}),
    build: () => ReportsCubit(repo),
    act: (cubit) => cubit.setRangeTab(2),
    verify: (cubit) {
      expect(cubit.state.rangeTab, 2);
      verify(() => repo.fetchReports(365, allBranches: false)).called(1);
    },
  );

  blocTest<ReportsCubit, ReportsState>(
    'setAllBranches(true) switches scope and reloads',
    setUp: () => when(() => repo.fetchReports(any(), allBranches: any(named: 'allBranches'))).thenAnswer((_) async => {}),
    build: () => ReportsCubit(repo),
    act: (cubit) => cubit.setAllBranches(true),
    verify: (cubit) {
      expect(cubit.state.allBranches, true);
      verify(() => repo.fetchReports(30, allBranches: true)).called(1);
    },
  );

  blocTest<ReportsCubit, ReportsState>(
    'later load failure (data already present) sets snackbarError, keeps old data',
    build: () => ReportsCubit(repo),
    act: (cubit) async {
      when(() => repo.fetchReports(any(), allBranches: any(named: 'allBranches'))).thenAnswer((_) async => {'totalRevenue': 50});
      await cubit.load();
      when(() => repo.fetchReports(any(), allBranches: any(named: 'allBranches'))).thenThrow(ApiError('server_error', 'Something went wrong.'));
      await cubit.load();
    },
    verify: (cubit) {
      expect(cubit.state.snackbarError, 'Something went wrong.');
      expect(cubit.state.data, isNotNull);
    },
  );
}
