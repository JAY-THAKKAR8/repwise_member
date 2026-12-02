import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/members/edit_member_cubit.dart';
import 'package:repwise_member/screens/staff/members/edit_member_repository.dart';

class MockEditMemberRepository extends Mock implements EditMemberRepository {}

void main() {
  late MockEditMemberRepository repo;
  setUp(() => repo = MockEditMemberRepository());

  blocTest<EditMemberCubit, EditMemberState>(
    'save success includes the whatsapp flag and sets done',
    seed: () => const EditMemberState(whatsapp: true),
    setUp: () => when(() => repo.update('m1', any())).thenAnswer((_) async {}),
    build: () => EditMemberCubit(repo, 'm1'),
    act: (cubit) => cubit.save(name: 'Asha', phone: '9876543210', email: '', address: ''),
    verify: (cubit) {
      expect(cubit.state.done, true);
      final body = verify(() => repo.update('m1', captureAny())).captured.single as Map<String, dynamic>;
      expect(body['whatsappOptIn'], true);
    },
  );

  blocTest<EditMemberCubit, EditMemberState>(
    'save only sends photo when it actually changed from the initial value',
    setUp: () => when(() => repo.update('m1', any())).thenAnswer((_) async {}),
    build: () => EditMemberCubit(repo, 'm1', initialPhoto: '/api/files/old'),
    act: (cubit) {
      cubit.setPhoto('data:image/jpeg;base64,abc');
      return cubit.save(name: 'Asha', phone: '9876543210', email: '', address: '', initialPhoto: '/api/files/old');
    },
    verify: (cubit) {
      final body = verify(() => repo.update('m1', captureAny())).captured.single as Map<String, dynamic>;
      expect(body['photo'], 'data:image/jpeg;base64,abc');
    },
  );

  blocTest<EditMemberCubit, EditMemberState>(
    'save omits photo when it did not change',
    setUp: () => when(() => repo.update('m1', any())).thenAnswer((_) async {}),
    build: () => EditMemberCubit(repo, 'm1', initialPhoto: '/api/files/old'),
    act: (cubit) => cubit.save(name: 'Asha', phone: '9876543210', email: '', address: '', initialPhoto: '/api/files/old'),
    verify: (cubit) {
      final body = verify(() => repo.update('m1', captureAny())).captured.single as Map<String, dynamic>;
      expect(body.containsKey('photo'), false);
    },
  );

  blocTest<EditMemberCubit, EditMemberState>(
    'save failure sets a blocking error',
    setUp: () => when(() => repo.update('m1', any())).thenThrow(ApiError('invalid', 'Phone already in use.')),
    build: () => EditMemberCubit(repo, 'm1'),
    act: (cubit) => cubit.save(name: 'Asha', phone: '9876543210', email: '', address: ''),
    verify: (cubit) => expect(cubit.state.error, 'Phone already in use.'),
  );
}
