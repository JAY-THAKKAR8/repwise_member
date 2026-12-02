import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/screens/staff/settings/audit_cubit.dart';
import 'package:repwise_member/screens/staff/settings/audit_repository.dart';

class MockAuditRepository extends Mock implements AuditRepository {}

void main() {
  late MockAuditRepository repo;
  setUp(() => repo = MockAuditRepository());

  blocTest<AuditCubit, AuditState>(
    'load success populates items',
    setUp: () => when(() => repo.fetchList(from: any(named: 'from'), to: any(named: 'to'))).thenAnswer((_) async => [
          {'_id': '1', 'action': 'member.create'},
        ]),
    build: () => AuditCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.items.length, 1),
  );

  blocTest<AuditCubit, AuditState>(
    'setDateRange updates from/to and reloads',
    setUp: () => when(() => repo.fetchList(from: any(named: 'from'), to: any(named: 'to'))).thenAnswer((_) async => []),
    build: () => AuditCubit(repo),
    act: (cubit) => cubit.setDateRange('2026-01-01', '2026-01-31'),
    verify: (cubit) {
      expect(cubit.state.from, '2026-01-01');
      verify(() => repo.fetchList(from: '2026-01-01', to: '2026-01-31')).called(1);
    },
  );
}
