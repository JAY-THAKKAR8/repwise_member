import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/billing/invoices_cubit.dart';
import 'package:repwise_member/screens/staff/billing/invoices_repository.dart';

class MockInvoicesRepository extends Mock implements InvoicesRepository {}

void main() {
  late MockInvoicesRepository repo;
  setUp(() => repo = MockInvoicesRepository());

  void stubList(Map<String, dynamic> Function(Invocation) answer) {
    when(() => repo.fetchList(status: any(named: 'status'), q: any(named: 'q'), from: any(named: 'from'), to: any(named: 'to'), page: any(named: 'page'))).thenAnswer((i) async => answer(i));
  }

  blocTest<InvoicesCubit, InvoicesState>(
    'load success populates items/statusCounts/total',
    setUp: () => stubList((_) => {
          'items': [
            {'_id': '1'},
          ],
          'statusCounts': {'unpaid': 1},
          'total': 1,
        }),
    build: () => InvoicesCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) {
      expect(cubit.state.items.length, 1);
      expect(cubit.state.total, 1);
      expect(cubit.state.firstLoad, false);
    },
  );

  blocTest<InvoicesCubit, InvoicesState>(
    'first load failure sets blocking error',
    setUp: () => when(() => repo.fetchList(status: any(named: 'status'), q: any(named: 'q'), from: any(named: 'from'), to: any(named: 'to'), page: any(named: 'page')))
        .thenThrow(ApiError('network_error', 'Could not reach the server.')),
    build: () => InvoicesCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.error, 'Could not reach the server.'),
  );

  blocTest<InvoicesCubit, InvoicesState>(
    'setStatus resets to all-caps query and reloads',
    setUp: () => stubList((_) => {'items': [], 'statusCounts': {}, 'total': 0}),
    build: () => InvoicesCubit(repo),
    act: (cubit) => cubit.setStatus('paid'),
    verify: (cubit) {
      verify(() => repo.fetchList(status: 'paid', q: any(named: 'q'), from: any(named: 'from'), to: any(named: 'to'), page: 1)).called(1);
      expect(cubit.state.status, 'paid');
    },
  );

  blocTest<InvoicesCubit, InvoicesState>(
    'loadMore appends next page',
    setUp: () {
      var call = 0;
      stubList((_) {
        call++;
        if (call == 1) {
          return {
            'items': List.generate(invoicesPageSize, (i) => {'_id': '$i'}),
            'statusCounts': {},
            'total': invoicesPageSize + 1,
          };
        }
        return {
          'items': [
            {'_id': 'last'},
          ],
          'statusCounts': {},
          'total': invoicesPageSize + 1,
        };
      });
    },
    build: () => InvoicesCubit(repo),
    act: (cubit) async {
      await cubit.load();
      await cubit.loadMore();
    },
    verify: (cubit) {
      expect(cubit.state.items.length, invoicesPageSize + 1);
      expect(cubit.state.hasMore, false);
    },
  );
}
