import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/equipment/equipment_cubit.dart';
import 'package:repwise_member/screens/staff/equipment/equipment_repository.dart';

class MockEquipmentRepository extends Mock implements EquipmentRepository {}

void main() {
  late MockEquipmentRepository repo;

  setUp(() {
    repo = MockEquipmentRepository();
  });

  ({List<dynamic> items, int total}) listResult(List<dynamic> items, int total) => (items: items, total: total);

  void stubList(Future<({List<dynamic> items, int total})> Function(Invocation) answer) {
    when(() => repo.fetchList(category: any(named: 'category'), status: any(named: 'status'), search: any(named: 'search'), page: any(named: 'page'), limit: any(named: 'limit'))).thenAnswer(answer);
  }

  void stubListThrows(ApiError e) {
    when(() => repo.fetchList(category: any(named: 'category'), status: any(named: 'status'), search: any(named: 'search'), page: any(named: 'page'), limit: any(named: 'limit'))).thenThrow(e);
  }

  group('EquipmentCubit.load', () {
    blocTest<EquipmentCubit, EquipmentState>(
      'first load success: loading -> loaded, firstLoad cleared',
      setUp: () {
        stubList((_) async => listResult([
              {'_id': '1', 'name': 'Treadmill'},
            ], 1));
        when(() => repo.fetchSummary()).thenAnswer((_) async => {'totalCount': 1, 'totalAssetValue': 100000});
      },
      build: () => EquipmentCubit(repo),
      act: (cubit) => cubit.load(),
      expect: () => [
        isA<EquipmentState>().having((s) => s.loading, 'loading', true).having((s) => s.firstLoad, 'firstLoad', true),
        isA<EquipmentState>()
            .having((s) => s.loading, 'loading', false)
            .having((s) => s.firstLoad, 'firstLoad', false)
            .having((s) => s.items.length, 'items.length', 1)
            .having((s) => s.total, 'total', 1)
            .having((s) => s.error, 'error', isNull),
      ],
    );

    blocTest<EquipmentCubit, EquipmentState>(
      'first load failure: sets blocking error, not snackbar',
      setUp: () => stubListThrows(ApiError('network_error', 'Could not reach the server.')),
      build: () => EquipmentCubit(repo),
      act: (cubit) => cubit.load(),
      verify: (cubit) {
        expect(cubit.state.error, 'Could not reach the server.');
        expect(cubit.state.snackbarError, isNull);
        expect(cubit.state.firstLoad, false);
      },
    );

    blocTest<EquipmentCubit, EquipmentState>(
      'later load failure (not first load): sets snackbarError, keeps old items, no blocking error',
      build: () => EquipmentCubit(repo),
      act: (cubit) async {
        stubList((_) async => listResult([
              {'_id': '1', 'name': 'Treadmill'},
            ], 1));
        when(() => repo.fetchSummary()).thenAnswer((_) async => {});
        await cubit.load(); // first load succeeds, firstLoad becomes false

        stubListThrows(ApiError('server_error', 'Something went wrong.'));
        await cubit.load(); // later load fails
      },
      verify: (cubit) {
        expect(cubit.state.snackbarError, 'Something went wrong.');
        expect(cubit.state.error, isNull);
        expect(cubit.state.items.length, 1, reason: 'old items must survive a later failed reload');
      },
    );
  });

  group('EquipmentCubit filters', () {
    setUp(() {
      stubList((_) async => listResult([], 0));
      when(() => repo.fetchSummary()).thenAnswer((_) async => {});
    });

    blocTest<EquipmentCubit, EquipmentState>(
      'setCategory updates state.category and re-loads with it',
      build: () => EquipmentCubit(repo),
      act: (cubit) => cubit.setCategory('cardio'),
      wait: const Duration(milliseconds: 10),
      verify: (cubit) {
        verify(() => repo.fetchList(category: 'cardio', status: any(named: 'status'), search: any(named: 'search'), page: 1, limit: equipmentPageSize)).called(1);
        expect(cubit.state.category, 'cardio');
      },
    );

    blocTest<EquipmentCubit, EquipmentState>(
      'setCategory with the same value as the initial state is a no-op (no fetch at all)',
      build: () => EquipmentCubit(repo),
      act: (cubit) => cubit.setCategory(''),
      wait: const Duration(milliseconds: 10),
      verify: (cubit) {
        verifyNever(() => repo.fetchList(category: any(named: 'category'), status: any(named: 'status'), search: any(named: 'search'), page: any(named: 'page'), limit: any(named: 'limit')));
      },
    );

    blocTest<EquipmentCubit, EquipmentState>(
      'setStatus updates state.status and re-loads with it',
      build: () => EquipmentCubit(repo),
      act: (cubit) => cubit.setStatus('active'),
      wait: const Duration(milliseconds: 10),
      verify: (cubit) {
        verify(() => repo.fetchList(category: any(named: 'category'), status: 'active', search: any(named: 'search'), page: 1, limit: equipmentPageSize)).called(1);
        expect(cubit.state.status, 'active');
      },
    );

    blocTest<EquipmentCubit, EquipmentState>(
      'setSearch updates state.search and re-loads with it',
      build: () => EquipmentCubit(repo),
      act: (cubit) => cubit.setSearch('treadmill'),
      wait: const Duration(milliseconds: 10),
      verify: (cubit) {
        verify(() => repo.fetchList(category: any(named: 'category'), status: any(named: 'status'), search: 'treadmill', page: 1, limit: equipmentPageSize)).called(1);
        expect(cubit.state.search, 'treadmill');
      },
    );
  });

  group('EquipmentCubit.loadMore', () {
    blocTest<EquipmentCubit, EquipmentState>(
      'appends next page and stays loadingMore=false after',
      build: () => EquipmentCubit(repo),
      act: (cubit) async {
        var call = 0;
        stubList((_) async {
          call++;
          if (call == 1) return listResult(List.generate(equipmentPageSize, (i) => {'_id': '$i'}), equipmentPageSize + 1);
          return listResult([
            {'_id': 'last'},
          ], equipmentPageSize + 1);
        });
        when(() => repo.fetchSummary()).thenAnswer((_) async => {});
        await cubit.load();
        await cubit.loadMore();
      },
      verify: (cubit) {
        expect(cubit.state.items.length, equipmentPageSize + 1);
        expect(cubit.state.loadingMore, false);
        expect(cubit.state.hasMore, false);
      },
    );

    blocTest<EquipmentCubit, EquipmentState>(
      'does nothing when there is no more data',
      build: () => EquipmentCubit(repo),
      act: (cubit) async {
        stubList((_) async => listResult([
              {'_id': '1'},
            ], 1));
        when(() => repo.fetchSummary()).thenAnswer((_) async => {});
        await cubit.load();
        await cubit.loadMore();
      },
      verify: (cubit) {
        // Only the one explicit load() call above, never loadMore's — hasMore was already false.
        verify(() => repo.fetchList(category: any(named: 'category'), status: any(named: 'status'), search: any(named: 'search'), page: any(named: 'page'), limit: any(named: 'limit'))).called(1);
      },
    );
  });
}
