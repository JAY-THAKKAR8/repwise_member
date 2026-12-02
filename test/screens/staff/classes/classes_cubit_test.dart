import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/classes/classes_cubit.dart';
import 'package:repwise_member/screens/staff/classes/classes_repository.dart';

class MockClassesRepository extends Mock implements ClassesRepository {}

void main() {
  late MockClassesRepository repo;
  setUp(() => repo = MockClassesRepository());

  blocTest<ClassesCubit, ClassesState>(
    'load success populates items',
    setUp: () => when(() => repo.fetchList()).thenAnswer((_) async => [
          {'_id': 'c1', 'name': 'Zumba', 'day': 0, 'start': '10:00', 'end': '11:00', 'capacity': 10, 'price': 0, 'color': 'blue', 'enrolled': 3, 'notBilledThisMonth': 0},
        ]),
    build: () => ClassesCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) {
      expect(cubit.state.items.length, 1);
      expect(cubit.state.firstLoad, false);
    },
  );

  blocTest<ClassesCubit, ClassesState>(
    'first load failure sets blocking error',
    setUp: () => when(() => repo.fetchList()).thenThrow(ApiError('network_error', 'Could not reach the server.')),
    build: () => ClassesCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.error, 'Could not reach the server.'),
  );

  blocTest<ClassesCubit, ClassesState>(
    'later load failure (data already present) sets snackbarError, keeps old data',
    build: () => ClassesCubit(repo),
    act: (cubit) async {
      when(() => repo.fetchList()).thenAnswer((_) async => [
            {'_id': 'c1', 'name': 'Zumba', 'day': 0, 'start': '10:00', 'end': '11:00', 'capacity': 10, 'price': 0, 'color': 'blue', 'enrolled': 3, 'notBilledThisMonth': 0},
          ]);
      await cubit.load();
      when(() => repo.fetchList()).thenThrow(ApiError('server_error', 'Something went wrong.'));
      await cubit.load();
    },
    verify: (cubit) {
      expect(cubit.state.snackbarError, 'Something went wrong.');
      expect(cubit.state.items.length, 1);
    },
  );
}
