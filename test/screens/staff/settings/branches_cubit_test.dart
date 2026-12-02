import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/settings/branches_cubit.dart';
import 'package:repwise_member/screens/staff/settings/branches_repository.dart';

class MockBranchesRepository extends Mock implements BranchesRepository {}

void main() {
  late MockBranchesRepository repo;
  setUp(() => repo = MockBranchesRepository());

  blocTest<BranchesCubit, BranchesState>(
    'load success populates items',
    setUp: () => when(() => repo.fetchList()).thenAnswer((_) async => [
          {'_id': '1', 'name': 'Main'},
        ]),
    build: () => BranchesCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.items.length, 1),
  );

  blocTest<BranchesCubit, BranchesState>(
    'first load failure sets blocking error',
    setUp: () => when(() => repo.fetchList()).thenThrow(ApiError('network_error', 'Could not reach the server.')),
    build: () => BranchesCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.error, 'Could not reach the server.'),
  );
}
