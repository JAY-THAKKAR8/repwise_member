import 'dart:typed_data';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/screens/staff/settings/import_cubit.dart';
import 'package:repwise_member/screens/staff/settings/import_repository.dart';

class MockImportRepository extends Mock implements ImportRepository {}

void main() {
  late MockImportRepository repo;
  setUp(() => repo = MockImportRepository());

  Uint8List csv(String text) => Uint8List.fromList(text.codeUnits);

  blocTest<ImportCubit, ImportState>(
    'pickFile parses the CSV and auto-guesses the column mapping',
    setUp: () => when(() => repo.pickCsvBytes()).thenAnswer((_) async => csv('Name,Mobile\nAsha,9876543210\n')),
    build: () => ImportCubit(repo),
    act: (cubit) => cubit.pickFile(),
    verify: (cubit) {
      expect(cubit.state.body.length, 1);
      expect(cubit.state.map['name'], 0);
      expect(cubit.state.map['phone'], 1);
      expect(cubit.state.mapped.first['name'], 'Asha');
    },
  );

  blocTest<ImportCubit, ImportState>(
    'pickFile no-ops when the picker returns nothing',
    setUp: () => when(() => repo.pickCsvBytes()).thenAnswer((_) async => null),
    build: () => ImportCubit(repo),
    act: (cubit) => cubit.pickFile(),
    expect: () => [],
  );

  blocTest<ImportCubit, ImportState>(
    'runImport records per-row results and clears importing when done',
    seed: () => const ImportState(rows: [
      ['Name', 'Mobile'],
      ['Asha', '9876543210'],
    ], map: {
      'name': 0,
      'phone': 1,
    }),
    setUp: () => when(() => repo.importBatch(any())).thenAnswer((_) async => [
          {'ok': true},
        ]),
    build: () => ImportCubit(repo),
    act: (cubit) => cubit.runImport([0]),
    verify: (cubit) {
      expect(cubit.state.importing, false);
      expect(cubit.state.results[0]!['ok'], true);
    },
  );
}
