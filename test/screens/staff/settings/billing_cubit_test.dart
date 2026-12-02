import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/settings/billing_cubit.dart';
import 'package:repwise_member/screens/staff/settings/billing_repository.dart';

class MockBillingRepository extends Mock implements BillingRepository {}

void main() {
  late MockBillingRepository repo;
  setUp(() => repo = MockBillingRepository());

  blocTest<BillingCubit, BillingState>(
    'load success populates sub (payments empty for a non-owner session)',
    setUp: () => when(() => repo.fetchSubscription()).thenAnswer((_) async => {'phase': 'active'}),
    build: () => BillingCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) {
      expect(cubit.state.sub?['phase'], 'active');
      expect(cubit.state.firstLoad, false);
    },
  );

  blocTest<BillingCubit, BillingState>(
    'first load failure sets blocking error',
    setUp: () => when(() => repo.fetchSubscription()).thenThrow(ApiError('network_error', 'Could not reach the server.')),
    build: () => BillingCubit(repo),
    act: (cubit) => cubit.load(),
    verify: (cubit) => expect(cubit.state.error, 'Could not reach the server.'),
  );

  blocTest<BillingCubit, BillingState>(
    'cancelPayment success reloads',
    setUp: () {
      when(() => repo.cancelPayment('p1')).thenAnswer((_) async {});
      when(() => repo.fetchSubscription()).thenAnswer((_) async => {'phase': 'active'});
    },
    build: () => BillingCubit(repo),
    act: (cubit) => cubit.cancelPayment('p1'),
    verify: (cubit) => verify(() => repo.fetchSubscription()).called(1),
  );
}
