import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:repwise_member/core/api_error.dart';
import 'package:repwise_member/screens/staff/leads/leads_repository.dart';
import 'package:repwise_member/screens/staff/leads/leads_screen.dart';

class MockLeadsRepository extends Mock implements LeadsRepository {}

// Same pre-existing debug-only ListTile/DecoratedBox ink assertion covered in
// equipment_screen_widget_test.dart — swallow it here too.
void _ignoreListTileInkAssertion(WidgetTester tester) {
  final e = tester.takeException();
  if (e != null && !e.toString().contains('ListTile background color or ink splashes may be invisible')) throw e;
}

void main() {
  late MockLeadsRepository repo;

  final lead = {'_id': 'l1', 'name': 'Asha Rao', 'phone': '9876543210', 'stage': 'new'};

  setUp(() {
    repo = MockLeadsRepository();
    when(() => repo.fetchList(q: any(named: 'q'), from: any(named: 'from'), to: any(named: 'to'))).thenAnswer((_) async => [Map<String, dynamic>.from(lead)]);
    when(() => repo.fetchReferrals()).thenAnswer((_) async => []);
  });

  // Narrow (phone) layout path in LeadsScreen triggers below width 700 — set
  // the actual test view size rather than just wrapping in a SizedBox, since
  // the root view otherwise imposes its own (800x600 default) constraints.
  void setNarrowView(WidgetTester tester) {
    tester.view.physicalSize = const Size(480, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget harness() => MaterialApp(home: LeadsScreen(repository: repo));

  testWidgets('optimistic stage move updates the UI before the PATCH resolves, and keeps it on success', (tester) async {
    setNarrowView(tester);
    final gate = Completer<void>();
    when(() => repo.updateStage('l1', 'contacted')).thenAnswer((_) => gate.future);

    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    _ignoreListTileInkAssertion(tester);

    // Default filter chip is "New" — the lead card with its next-stage action is visible.
    expect(find.text('Mark contacted'), findsOneWidget);

    await tester.tap(find.text('Mark contacted'));
    await tester.pump(); // optimistic emit happens synchronously before the awaited PATCH

    // Card list is filtered to stage == 'new'; the lead already shows as moved,
    // so it drops out of the "New" filter immediately, before the PATCH resolves.
    expect(find.text('Mark contacted'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    _ignoreListTileInkAssertion(tester);
    expect(find.text('Mark contacted'), findsNothing);
  });

  testWidgets('a failed PATCH rolls the optimistic move back and surfaces the error', (tester) async {
    setNarrowView(tester);
    when(() => repo.updateStage('l1', 'contacted')).thenThrow(ApiError('conflict', 'Could not update stage.'));

    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    _ignoreListTileInkAssertion(tester);

    await tester.tap(find.text('Mark contacted'));
    await tester.pumpAndSettle();
    _ignoreListTileInkAssertion(tester);

    expect(find.text('Mark contacted'), findsOneWidget);
    expect(find.text('Could not update stage.'), findsOneWidget);
  });
}
