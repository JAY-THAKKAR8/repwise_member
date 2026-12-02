import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/billing/invoice_detail_cubit.dart';
import 'package:repwise_member/screens/staff/billing/invoice_detail_repository.dart';

class MockInvoiceDetailRepository extends Mock implements InvoiceDetailRepository {}

void main() {
  late MockInvoiceDetailRepository repo;
  setUp(() {
    repo = MockInvoiceDetailRepository();
    registerFallbackValue(<String, dynamic>{});
  });

  blocTest<InvoiceDetailCubit, InvoiceDetailState>(
    'load success populates data',
    setUp: () => when(() => repo.fetchOne('inv1')).thenAnswer((_) async => {
          'invoice': {'number': 'REP/1'},
        }),
    build: () => InvoiceDetailCubit(repo, 'inv1'),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.data, isNotNull),
  );

  blocTest<InvoiceDetailCubit, InvoiceDetailState>(
    'voidInvoice success marks changed and reloads',
    setUp: () {
      when(() => repo.voidInvoice('inv1', 'mistake')).thenAnswer((_) async {});
      when(() => repo.fetchOne('inv1')).thenAnswer((_) async => {
            'invoice': {'status': 'void'},
          });
    },
    build: () => InvoiceDetailCubit(repo, 'inv1'),
    act: (cubit) async {
      final ok = await cubit.voidInvoice('mistake');
      expect(ok, true);
    },
    verify: (cubit) => expect(cubit.state.changed, true),
  );

  blocTest<InvoiceDetailCubit, InvoiceDetailState>(
    'voidInvoice failure sets snackbarError, does not mark changed',
    setUp: () => when(() => repo.voidInvoice('inv1', 'x')).thenThrow(ApiError('conflict', 'Already paid.')),
    build: () => InvoiceDetailCubit(repo, 'inv1'),
    act: (cubit) async {
      final ok = await cubit.voidInvoice('x');
      expect(ok, false);
    },
    verify: (cubit) {
      expect(cubit.state.snackbarError, 'Already paid.');
      expect(cubit.state.changed, false);
    },
  );

  blocTest<InvoiceDetailCubit, InvoiceDetailState>(
    'creditNote success marks changed and reloads',
    setUp: () {
      when(() => repo.creditNote('inv1', any())).thenAnswer((_) async {});
      when(() => repo.fetchOne('inv1')).thenAnswer((_) async => {
            'invoice': {'status': 'credited'},
          });
    },
    build: () => InvoiceDetailCubit(repo, 'inv1'),
    act: (cubit) async {
      final ok = await cubit.creditNote({'amount': 100, 'reason': 'refund'});
      expect(ok, true);
    },
    verify: (cubit) => expect(cubit.state.changed, true),
  );
}
