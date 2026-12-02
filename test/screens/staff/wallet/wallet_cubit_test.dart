import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/screens/staff/wallet/wallet_cubit.dart';
import 'package:repwise_member/screens/staff/wallet/wallet_repository.dart';

class MockWalletRepository extends Mock implements WalletRepository {}

void main() {
  late MockWalletRepository repo;

  setUp(() {
    repo = MockWalletRepository();
    when(() => repo.fetchBalance()).thenAnswer((_) async => {'balance': 100});
    when(() => repo.fetchPackages()).thenAnswer((_) async => []);
  });

  blocTest<WalletCubit, WalletState>(
    'load populates transactions/messages with their totals',
    setUp: () {
      when(() => repo.fetchTransactions(page: 1)).thenAnswer((_) async => (items: List.filled(20, {'type': 'CREDIT_PURCHASE'}), total: 45));
      when(() => repo.fetchMessages(page: 1)).thenAnswer((_) async => (items: List.filled(20, {'status': 'sent'}), total: 30));
    },
    build: () => WalletCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) {
      expect(cubit.state.transactions.length, 20);
      expect(cubit.state.transactionsTotal, 45);
      expect(cubit.state.hasMoreTransactions, true);
      expect(cubit.state.messages.length, 20);
      expect(cubit.state.messagesTotal, 30);
      expect(cubit.state.hasMoreMessages, true);
    },
  );

  blocTest<WalletCubit, WalletState>(
    'loadMoreTransactions appends the next page and stops once exhausted',
    setUp: () {
      when(() => repo.fetchTransactions(page: 1)).thenAnswer((_) async => (items: List.filled(20, {'type': 'CREDIT_PURCHASE'}), total: 25));
      when(() => repo.fetchMessages(page: 1)).thenAnswer((_) async => (items: <dynamic>[], total: 0));
      when(() => repo.fetchTransactions(page: 2)).thenAnswer((_) async => (items: List.filled(5, {'type': 'DEBIT_SEND'}), total: 25));
    },
    build: () => WalletCubit(repo),
    act: (cubit) async {
      await cubit.load();
      await cubit.loadMoreTransactions();
      await cubit.loadMoreTransactions(); // no more pages — should no-op
    },
    verify: (cubit) {
      expect(cubit.state.transactions.length, 25);
      expect(cubit.state.hasMoreTransactions, false);
      verify(() => repo.fetchTransactions(page: 2)).called(1);
    },
  );

  blocTest<WalletCubit, WalletState>(
    'loadMoreMessages appends the next page',
    setUp: () {
      when(() => repo.fetchTransactions(page: 1)).thenAnswer((_) async => (items: <dynamic>[], total: 0));
      when(() => repo.fetchMessages(page: 1)).thenAnswer((_) async => (items: List.filled(20, {'status': 'sent'}), total: 22));
      when(() => repo.fetchMessages(page: 2)).thenAnswer((_) async => (items: List.filled(2, {'status': 'sent'}), total: 22));
    },
    build: () => WalletCubit(repo),
    act: (cubit) async {
      await cubit.load();
      await cubit.loadMoreMessages();
    },
    verify: (cubit) {
      expect(cubit.state.messages.length, 22);
      expect(cubit.state.hasMoreMessages, false);
    },
  );
}
