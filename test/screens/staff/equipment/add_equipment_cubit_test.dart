import 'dart:typed_data';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/equipment/add_equipment_cubit.dart';
import 'package:repwise_member/screens/staff/equipment/add_equipment_repository.dart';

class MockAddEquipmentRepository extends Mock implements AddEquipmentRepository {}

void main() {
  late MockAddEquipmentRepository repo;
  setUp(() => repo = MockAddEquipmentRepository());

  blocTest<AddEquipmentCubit, AddEquipmentState>(
    'addPhoto appends a base64 data URI from the picker',
    setUp: () => when(() => repo.pickPhoto()).thenAnswer((_) async => Uint8List.fromList([1, 2, 3])),
    build: () => AddEquipmentCubit(repo, initialCategory: 'cardio'),
    act: (cubit) => cubit.addPhoto(),
    verify: (cubit) => expect(cubit.state.photos.single.startsWith('data:image/jpeg;base64,'), true),
  );

  blocTest<AddEquipmentCubit, AddEquipmentState>(
    'save without a name sets a blocking error without calling the repo',
    build: () => AddEquipmentCubit(repo, initialCategory: 'cardio'),
    act: (cubit) => cubit.save(name: '', assetTag: '', brand: '', model: '', vendor: '', location: '', serviceDayText: '0', costText: '0'),
    verify: (cubit) {
      expect(cubit.state.error, 'Enter the equipment name');
      verifyNever(() => repo.create(any()));
    },
  );

  blocTest<AddEquipmentCubit, AddEquipmentState>(
    'save success sets done',
    setUp: () => when(() => repo.create(any())).thenAnswer((_) async {}),
    build: () => AddEquipmentCubit(repo, initialCategory: 'cardio'),
    act: (cubit) => cubit.save(name: 'Treadmill', assetTag: '', brand: '', model: '', vendor: '', location: '', serviceDayText: '0', costText: '0'),
    verify: (cubit) => expect(cubit.state.done, true),
  );

  blocTest<AddEquipmentCubit, AddEquipmentState>(
    'save failure sets a blocking error',
    setUp: () => when(() => repo.create(any())).thenThrow(ApiError('invalid', 'Could not save equipment.')),
    build: () => AddEquipmentCubit(repo, initialCategory: 'cardio'),
    act: (cubit) => cubit.save(name: 'Treadmill', assetTag: '', brand: '', model: '', vendor: '', location: '', serviceDayText: '0', costText: '0'),
    verify: (cubit) => expect(cubit.state.error, 'Could not save equipment.'),
  );
}
