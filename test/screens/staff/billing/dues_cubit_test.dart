import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/billing/dues_cubit.dart';
import 'package:repwise_member/screens/staff/billing/dues_repository.dart';

class MockDuesRepository extends Mock implements DuesRepository {}

void main() {
  late MockDuesRepository repo;
  setUp(() => repo = MockDuesRepository());

  blocTest<DuesCubit, DuesState>(
    'load success populates items/totalDue/count',
    setUp: () => when(() => repo.fetchList(page: any(named: 'page'))).thenAnswer((_) async => {
          'items': [
            {'_id': '1', 'due': 50000},
          ],
          'total': 50000,
          'count': 1,
        }),
    build: () => DuesCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) {
      expect(cubit.state.items.length, 1);
      expect(cubit.state.totalDue, 50000);
      expect(cubit.state.count, 1);
    },
  );

  blocTest<DuesCubit, DuesState>(
    'first load failure sets blocking error',
    setUp: () => when(() => repo.fetchList(page: any(named: 'page'))).thenThrow(ApiError('network_error', 'Could not reach the server.')),
    build: () => DuesCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.error, 'Could not reach the server.'),
  );

  blocTest<DuesCubit, DuesState>(
    'loadMore does nothing once hasMore is false',
    setUp: () => when(() => repo.fetchList(page: any(named: 'page'))).thenAnswer((_) async => {
          'items': [
            {'_id': '1'},
          ],
          'total': 0,
          'count': 1,
        }),
    build: () => DuesCubit(repo),
    act: (cubit) async {
      await cubit.load();
      await cubit.loadMore();
    },
    verify: (cubit) => verify(() => repo.fetchList(page: any(named: 'page'))).called(1),
  );
}
