import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/classes/class_form_cubit.dart';
import 'package:repwise_member/screens/staff/classes/classes_repository.dart';

class MockClassesRepository extends Mock implements ClassesRepository {}

void main() {
  late MockClassesRepository repo;
  setUp(() => repo = MockClassesRepository());

  blocTest<ClassFormCubit, ClassFormState>(
    'loadTrainers success populates trainers',
    setUp: () => when(() => repo.fetchTrainers()).thenAnswer((_) async => [
          {'_id': 't1', 'name': 'Asha', 'role': 'trainer'},
        ]),
    build: () => ClassFormCubit(repo),
    act: (cubit) => cubit.loadTrainers(),
    verify: (cubit) {
      expect(cubit.state.trainers.length, 1);
      expect(cubit.state.loadingTrainers, false);
    },
  );

  blocTest<ClassFormCubit, ClassFormState>(
    'save (new) creates with the picked days and sets done',
    setUp: () => when(() => repo.create(any(), any())).thenAnswer((_) async {}),
    build: () => ClassFormCubit(repo),
    act: (cubit) => cubit.save({'name': 'Zumba'}, days: [0, 2]),
    verify: (cubit) {
      verify(() => repo.create({'name': 'Zumba'}, [0, 2])).called(1);
      expect(cubit.state.done, true);
      expect(cubit.state.saving, false);
    },
  );

  blocTest<ClassFormCubit, ClassFormState>(
    'save (edit) patches by id and sets done',
    setUp: () => when(() => repo.update('c1', any())).thenAnswer((_) async {}),
    build: () => ClassFormCubit(repo, classId: 'c1'),
    act: (cubit) => cubit.save({'name': 'Zumba', 'day': 1}),
    verify: (cubit) {
      verify(() => repo.update('c1', {'name': 'Zumba', 'day': 1})).called(1);
      expect(cubit.state.done, true);
    },
  );

  blocTest<ClassFormCubit, ClassFormState>(
    'save failure sets a blocking error, not done',
    setUp: () => when(() => repo.create(any(), any())).thenThrow(ApiError('validation', 'End time must be after start time.')),
    build: () => ClassFormCubit(repo),
    act: (cubit) => cubit.save({'name': 'Zumba'}, days: [0]),
    verify: (cubit) {
      expect(cubit.state.error, 'End time must be after start time.');
      expect(cubit.state.done, false);
    },
  );

  blocTest<ClassFormCubit, ClassFormState>(
    'delete success sets deleted',
    setUp: () => when(() => repo.delete('c1')).thenAnswer((_) async {}),
    build: () => ClassFormCubit(repo, classId: 'c1'),
    act: (cubit) => cubit.delete(),
    verify: (cubit) => expect(cubit.state.deleted, true),
  );

  blocTest<ClassFormCubit, ClassFormState>(
    'loadRoster populates roster and price',
    setUp: () => when(() => repo.fetchBilling('c1')).thenAnswer((_) async => (
          price: 50000,
          items: [
            {'memberId': 'm1', 'memberName': 'Priya', 'lastInvoice': null, 'billedThisMonth': false},
          ],
        )),
    build: () => ClassFormCubit(repo, classId: 'c1'),
    act: (cubit) => cubit.loadRoster(),
    verify: (cubit) {
      expect(cubit.state.roster?.length, 1);
      expect(cubit.state.rosterPrice, 50000);
    },
  );

  blocTest<ClassFormCubit, ClassFormState>(
    'enroll success reloads the roster and returns the invoice info',
    setUp: () {
      when(() => repo.enroll('c1', 'm1')).thenAnswer((_) async => {'ok': true, 'invoiceId': 'i1', 'invoiceTotal': 50000});
      when(() => repo.fetchBilling('c1')).thenAnswer((_) async => (
            price: 50000,
            items: [
              {'memberId': 'm1', 'memberName': 'Priya', 'lastInvoice': null, 'billedThisMonth': true},
            ],
          ));
    },
    build: () => ClassFormCubit(repo, classId: 'c1'),
    act: (cubit) async {
      final r = await cubit.enroll('m1');
      expect(r?['invoiceTotal'], 50000);
    },
    verify: (cubit) => expect(cubit.state.roster?.length, 1),
  );

  blocTest<ClassFormCubit, ClassFormState>(
    'enroll failure sets snackbarError and returns null',
    setUp: () => when(() => repo.enroll('c1', 'm1')).thenThrow(ApiError('conflict', 'Priya is already enrolled.')),
    build: () => ClassFormCubit(repo, classId: 'c1'),
    act: (cubit) async {
      final r = await cubit.enroll('m1');
      expect(r, isNull);
    },
    verify: (cubit) => expect(cubit.state.snackbarError, 'Priya is already enrolled.'),
  );
}
