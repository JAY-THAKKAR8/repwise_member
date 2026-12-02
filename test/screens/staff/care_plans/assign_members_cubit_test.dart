import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/screens/staff/care_plans/assign_members_cubit.dart';
import 'package:repwise_member/screens/staff/care_plans/care_plans_repository.dart';

class MockCarePlansRepository extends Mock implements CarePlansRepository {}

void main() {
  late MockCarePlansRepository repo;
  setUp(() => repo = MockCarePlansRepository());

  blocTest<AssignMembersCubit, AssignMembersState>(
    'toggle adds then removes a member from the selection',
    build: () => AssignMembersCubit(repo, 'plan1', initiallyAssigned: const []),
    act: (cubit) {
      cubit.toggle({'_id': 'm1', 'name': 'Asha'});
      cubit.toggle({'_id': 'm1', 'name': 'Asha'});
    },
    expect: () => [
      isA<AssignMembersState>().having((s) => s.selected.containsKey('m1'), 'has m1', true),
      isA<AssignMembersState>().having((s) => s.selected.containsKey('m1'), 'has m1', false),
    ],
  );

  blocTest<AssignMembersCubit, AssignMembersState>(
    'save sends the selected member ids and sets done',
    build: () => AssignMembersCubit(repo, 'plan1', initiallyAssigned: const [
      {'_id': 'm1', 'name': 'Asha'},
    ]),
    setUp: () => when(() => repo.assign('plan1', ['m1'])).thenAnswer((_) async {}),
    act: (cubit) => cubit.save(),
    verify: (cubit) => expect(cubit.state.done, true),
  );
}
