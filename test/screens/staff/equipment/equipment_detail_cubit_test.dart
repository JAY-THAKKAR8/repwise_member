import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/equipment/equipment_detail_cubit.dart';
import 'package:repwise_member/screens/staff/equipment/equipment_detail_repository.dart';

class MockEquipmentDetailRepository extends Mock implements EquipmentDetailRepository {}

void main() {
  late MockEquipmentDetailRepository repo;
  setUp(() => repo = MockEquipmentDetailRepository());

  blocTest<EquipmentDetailCubit, EquipmentDetailState>(
    'load success populates equipment and logs',
    setUp: () => when(() => repo.fetchOne('e1')).thenAnswer((_) async => {
          'equipment': {'name': 'Treadmill'},
          'serviceLogs': [
            {'cost': 500},
          ],
        }),
    build: () => EquipmentDetailCubit(repo, 'e1'),
    act: (cubit) => cubit.load(),
    verify: (cubit) {
      expect(cubit.state.equipment?['name'], 'Treadmill');
      expect(cubit.state.logs.length, 1);
    },
  );

  blocTest<EquipmentDetailCubit, EquipmentDetailState>(
    'setStatus success marks changed and reloads',
    setUp: () {
      when(() => repo.setStatus('e1', 'under_maintenance', 'broke')).thenAnswer((_) async {});
      when(() => repo.fetchOne('e1')).thenAnswer((_) async => {
            'equipment': {'status': 'under_maintenance'},
            'serviceLogs': [],
          });
    },
    build: () => EquipmentDetailCubit(repo, 'e1'),
    act: (cubit) => cubit.setStatus('under_maintenance', 'broke'),
    verify: (cubit) => expect(cubit.state.changed, true),
  );

  blocTest<EquipmentDetailCubit, EquipmentDetailState>(
    'setStatus failure sets snackbarError, does not mark changed',
    setUp: () => when(() => repo.setStatus('e1', 'retired', 'x')).thenThrow(ApiError('conflict', 'Already retired.')),
    build: () => EquipmentDetailCubit(repo, 'e1'),
    act: (cubit) => cubit.setStatus('retired', 'x'),
    verify: (cubit) {
      expect(cubit.state.snackbarError, 'Already retired.');
      expect(cubit.state.changed, false);
    },
  );

  blocTest<EquipmentDetailCubit, EquipmentDetailState>(
    'logService success marks changed and reloads',
    setUp: () {
      when(() => repo.logService('e1', type: 'repair', description: 'fixed belt', cost: 50000)).thenAnswer((_) async {});
      when(() => repo.fetchOne('e1')).thenAnswer((_) async => {
            'equipment': {},
            'serviceLogs': [
              {'cost': 50000},
            ],
          });
    },
    build: () => EquipmentDetailCubit(repo, 'e1'),
    act: (cubit) => cubit.logService(type: 'repair', description: 'fixed belt', cost: 50000),
    verify: (cubit) {
      expect(cubit.state.changed, true);
      expect(cubit.state.logs.length, 1);
    },
  );
}
