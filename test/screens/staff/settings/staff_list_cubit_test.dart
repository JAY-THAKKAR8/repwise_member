import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/settings/staff_list_cubit.dart';
import 'package:repwise_member/screens/staff/settings/staff_repository.dart';

class MockStaffRepository extends Mock implements StaffRepository {}

void main() {
  late MockStaffRepository repo;
  setUp(() => repo = MockStaffRepository());

  blocTest<StaffListCubit, StaffListState>(
    'load success populates items',
    setUp: () => when(() => repo.fetchList()).thenAnswer((_) async => [
          {'_id': '1', 'name': 'A'},
        ]),
    build: () => StaffListCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.items.length, 1),
  );

  blocTest<StaffListCubit, StaffListState>(
    'first load failure sets blocking error',
    setUp: () => when(() => repo.fetchList()).thenThrow(ApiError('network_error', 'Could not reach the server.')),
    build: () => StaffListCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.error, 'Could not reach the server.'),
  );
}
