import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/billing/new_invoice_cubit.dart';
import 'package:repwise_member/screens/staff/billing/new_invoice_repository.dart';

class MockNewInvoiceRepository extends Mock implements NewInvoiceRepository {}

void main() {
  late MockNewInvoiceRepository repo;
  setUp(() => repo = MockNewInvoiceRepository());

  blocTest<NewInvoiceCubit, NewInvoiceState>(
    'addLine increments the line count',
    build: () => NewInvoiceCubit(repo),
    act: (cubit) => cubit.addLine(),
    verify: (cubit) => expect(cubit.state.lineCount, 2),
  );

  blocTest<NewInvoiceCubit, NewInvoiceState>(
    'save without a member sets a blocking error and does not call the repo',
    build: () => NewInvoiceCubit(repo),
    act: (cubit) => cubit.save(lines: const [], paymentText: ''),
    verify: (cubit) {
      expect(cubit.state.error, 'Pick a member');
      verifyNever(() => repo.createInvoice(any()));
    },
  );

  blocTest<NewInvoiceCubit, NewInvoiceState>(
    'save with a member creates the invoice',
    seed: () => const NewInvoiceState(member: {'_id': 'm1'}),
    setUp: () => when(() => repo.createInvoice(any())).thenAnswer((_) async {}),
    build: () => NewInvoiceCubit(repo),
    act: (cubit) => cubit.save(lines: const [
      {'description': 'Towel', 'qty': 1, 'unitPrice': 5000},
    ], paymentText: ''),
    verify: (cubit) => expect(cubit.state.done, true),
  );

  blocTest<NewInvoiceCubit, NewInvoiceState>(
    'save failure sets a blocking error',
    seed: () => const NewInvoiceState(member: {'_id': 'm1'}),
    setUp: () => when(() => repo.createInvoice(any())).thenThrow(ApiError('invalid', 'Could not create invoice.')),
    build: () => NewInvoiceCubit(repo),
    act: (cubit) => cubit.save(lines: const [], paymentText: ''),
    verify: (cubit) => expect(cubit.state.error, 'Could not create invoice.'),
  );
}
