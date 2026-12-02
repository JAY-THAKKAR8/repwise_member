import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/screens/staff/billing/record_payment_cubit.dart';
import 'package:repwise_member/screens/staff/billing/record_payment_repository.dart';

class MockRecordPaymentRepository extends Mock implements RecordPaymentRepository {}

void main() {
  late MockRecordPaymentRepository repo;
  setUp(() => repo = MockRecordPaymentRepository());

  blocTest<RecordPaymentCubit, RecordPaymentState>(
    'load populates open invoices',
    setUp: () => when(() => repo.fetchOpenInvoices('Asha')).thenAnswer((_) async => [
          {'_id': 'i1', 'number': 'INV-1', 'balance': 10000},
        ]),
    build: () => RecordPaymentCubit(repo),
    act: (cubit) => cubit.load('Asha'),
    verify: (cubit) {
      expect(cubit.state.invoices.length, 1);
      expect(cubit.state.loading, false);
    },
  );

  blocTest<RecordPaymentCubit, RecordPaymentState>(
    'submit success records the payment',
    seed: () => const RecordPaymentState(selected: {'_id': 'i1'}),
    setUp: () => when(() => repo.recordPayment('i1', amountPaise: 10000, method: 'cash')).thenAnswer((_) async {}),
    build: () => RecordPaymentCubit(repo),
    act: (cubit) => cubit.submit('100'),
    verify: (cubit) => expect(cubit.state.done, true),
  );

  blocTest<RecordPaymentCubit, RecordPaymentState>(
    'submit with no invoice selected no-ops',
    build: () => RecordPaymentCubit(repo),
    act: (cubit) => cubit.submit('100'),
    verify: (cubit) {
      expect(cubit.state.done, false);
      verifyNever(() => repo.recordPayment(any(), amountPaise: any(named: 'amountPaise'), method: any(named: 'method')));
    },
  );
}
