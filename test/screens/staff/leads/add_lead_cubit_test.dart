import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/leads/add_lead_cubit.dart';
import 'package:repwise_member/screens/staff/leads/add_lead_repository.dart';

class MockAddLeadRepository extends Mock implements AddLeadRepository {}

void main() {
  late MockAddLeadRepository repo;
  setUp(() => repo = MockAddLeadRepository());

  blocTest<AddLeadCubit, AddLeadState>(
    'save success sets done',
    setUp: () => when(() => repo.create(any())).thenAnswer((_) async {}),
    build: () => AddLeadCubit(repo),
    act: (cubit) => cubit.save(name: 'Asha', phone: '9876543210', interest: 'PT', note: ''),
    verify: (cubit) => expect(cubit.state.done, true),
  );

  blocTest<AddLeadCubit, AddLeadState>(
    'save failure sets a blocking error',
    setUp: () => when(() => repo.create(any())).thenThrow(ApiError('invalid', 'Could not add enquiry.')),
    build: () => AddLeadCubit(repo),
    act: (cubit) => cubit.save(name: 'Asha', phone: '9876543210', interest: '', note: ''),
    verify: (cubit) => expect(cubit.state.error, 'Could not add enquiry.'),
  );
}
