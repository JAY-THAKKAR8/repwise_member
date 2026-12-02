import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/macro_plans/macro_plan_detail_cubit.dart';
import 'package:repwise_member/screens/staff/macro_plans/macro_plans_repository.dart';

class MockMacroPlansRepository extends Mock implements MacroPlansRepository {}

void main() {
  late MockMacroPlansRepository repo;
  setUp(() => repo = MockMacroPlansRepository());

  blocTest<MacroPlanDetailCubit, MacroPlanDetailState>(
    'load populates meal item counts from the fetched plan',
    setUp: () => when(() => repo.fetchOne('p1')).thenAnswer((_) async => {
          'title': 'Cut',
          'goal': 'fat_loss',
          'meals': [
            {
              'name': 'Breakfast',
              'items': [
                {'food': 'Eggs'},
              ],
            },
          ],
        }),
    build: () => MacroPlanDetailCubit(repo, planId: 'p1'),
    act: (cubit) => cubit.load(),
    verify: (cubit) {
      expect(cubit.state.loading, false);
      expect(cubit.state.mealItemCounts, [1]);
      expect(cubit.state.goal, 'fat_loss');
    },
  );

  blocTest<MacroPlanDetailCubit, MacroPlanDetailState>(
    'addMeal and addItem grow the counts list',
    build: () => MacroPlanDetailCubit(repo),
    act: (cubit) {
      cubit.initCreate();
      cubit.addItem(0);
      cubit.addMeal();
    },
    verify: (cubit) => expect(cubit.state.mealItemCounts, [1, 0]),
  );

  blocTest<MacroPlanDetailCubit, MacroPlanDetailState>(
    'save as template with no member picked creates directly',
    build: () => MacroPlanDetailCubit(repo)..initCreate(),
    setUp: () => when(() => repo.create(any())).thenAnswer((_) async => {}),
    act: (cubit) => cubit.save(() => {'title': 'x'}),
    verify: (cubit) {
      expect(cubit.state.done, true);
      verify(() => repo.create({'title': 'x'})).called(1);
    },
  );

  blocTest<MacroPlanDetailCubit, MacroPlanDetailState>(
    'save not-as-template without a selected member sets a blocking error',
    build: () => MacroPlanDetailCubit(repo)
      ..initCreate()
      ..setAsTemplate(false),
    act: (cubit) => cubit.save(() => {'title': 'x'}),
    verify: (cubit) {
      expect(cubit.state.error, 'Pick a member first.');
      verifyNever(() => repo.create(any()));
    },
  );

  blocTest<MacroPlanDetailCubit, MacroPlanDetailState>(
    'save failure sets a blocking error',
    build: () => MacroPlanDetailCubit(repo)..initCreate(),
    setUp: () => when(() => repo.create(any())).thenThrow(ApiError('invalid', 'Could not save plan.')),
    act: (cubit) => cubit.save(() => {'title': 'x'}),
    verify: (cubit) => expect(cubit.state.error, 'Could not save plan.'),
  );
}
