import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/members/admission_cubit.dart';
import 'package:repwise_member/screens/staff/members/admission_repository.dart';

class MockAdmissionRepository extends Mock implements AdmissionRepository {}

void main() {
  late MockAdmissionRepository repo;
  setUp(() => repo = MockAdmissionRepository());

  blocTest<AdmissionCubit, AdmissionState>(
    'loadPlans populates active plans',
    setUp: () => when(() => repo.fetchActivePlans()).thenAnswer((_) async => [
          {'_id': 'p1', 'name': 'Monthly', 'price': 100000},
        ]),
    build: () => AdmissionCubit(repo),
    act: (cubit) => cubit.loadPlans(),
    verify: (cubit) {
      expect(cubit.state.plans.length, 1);
      expect(cubit.state.loadingPlans, false);
    },
  );

  blocTest<AdmissionCubit, AdmissionState>(
    'goToPlanStep rejects an incomplete profile',
    build: () => AdmissionCubit(repo),
    act: (cubit) => cubit.goToPlanStep(),
    verify: (cubit) {
      expect(cubit.state.step, 0);
      expect(cubit.state.error, isNotNull);
    },
  );

  blocTest<AdmissionCubit, AdmissionState>(
    'goToPlanStep advances once name/phone/consent are valid',
    seed: () => const AdmissionState(name: 'Asha', phone: '9876543210', consent: true),
    build: () => AdmissionCubit(repo),
    act: (cubit) => cubit.goToPlanStep(),
    verify: (cubit) => expect(cubit.state.step, 1),
  );

  blocTest<AdmissionCubit, AdmissionState>(
    'goToPaymentStep prefills the discounted total when empty',
    seed: () => AdmissionState(planId: 'p1', plans: const [
      {'_id': 'p1', 'price': 100000, 'joiningFee': 0},
    ]),
    build: () => AdmissionCubit(repo),
    act: (cubit) => cubit.goToPaymentStep(),
    verify: (cubit) => expect(cubit.state.paymentText, '1000'),
  );

  blocTest<AdmissionCubit, AdmissionState>(
    'finish success sends the full body including plan/payment and returns the member',
    seed: () => const AdmissionState(name: 'Asha', phone: '9876543210', email: 'a@b.com', consent: true, planId: 'p1', discountText: '0', paymentText: '1000'),
    setUp: () => when(() => repo.createMember(any())).thenAnswer((_) async => {'name': 'Asha', 'code': 'M001', 'pin': '1234'}),
    build: () => AdmissionCubit(repo),
    act: (cubit) => cubit.finish(),
    verify: (cubit) {
      expect(cubit.state.saving, false);
      final body = verify(() => repo.createMember(captureAny())).captured.single as Map<String, dynamic>;
      expect(body['planId'], 'p1');
      expect(body['payment'], {'amount': 100000, 'method': 'cash'});
    },
  );

  blocTest<AdmissionCubit, AdmissionState>(
    'finish failure sets a blocking error',
    seed: () => const AdmissionState(name: 'Asha', phone: '9876543210', consent: true),
    setUp: () => when(() => repo.createMember(any())).thenThrow(ApiError('invalid', 'Phone already exists.')),
    build: () => AdmissionCubit(repo),
    act: (cubit) => cubit.finish(),
    verify: (cubit) => expect(cubit.state.error, 'Phone already exists.'),
  );
}
