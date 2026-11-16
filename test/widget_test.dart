import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repwise_member/main.dart';

void main() {
  testWidgets('App boots to the splash gate', (WidgetTester tester) async {
    await tester.pumpWidget(const RepwiseMemberApp());
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
