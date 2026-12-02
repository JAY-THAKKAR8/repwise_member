import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/billing/credit_note_detail_cubit.dart';
import 'package:repwise_member/screens/staff/billing/credit_note_detail_repository.dart';

class MockCreditNoteDetailRepository extends Mock implements CreditNoteDetailRepository {}

void main() {
  late MockCreditNoteDetailRepository repo;
  setUp(() => repo = MockCreditNoteDetailRepository());

  blocTest<CreditNoteDetailCubit, CreditNoteDetailState>(
    'load success populates data',
    setUp: () => when(() => repo.fetchOne('cn1')).thenAnswer((_) async => {
          'creditNote': {'number': 'CN/1'},
        }),
    build: () => CreditNoteDetailCubit(repo, 'cn1'),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.data, isNotNull),
  );

  blocTest<CreditNoteDetailCubit, CreditNoteDetailState>(
    'load failure sets error',
    setUp: () => when(() => repo.fetchOne('cn1')).thenThrow(ApiError('not_found', 'Credit note not found.')),
    build: () => CreditNoteDetailCubit(repo, 'cn1'),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.error, 'Credit note not found.'),
  );
}
