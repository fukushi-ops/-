import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/screens/first_launch_term_setup_screen.dart';

void main() {
  testWidgets('starts with the annual term and confirms the selected term', (
    tester,
  ) async {
    String? selectedTerm;

    await tester.pumpWidget(
      MaterialApp(
        home: FirstLaunchTermSetupScreen(
          schoolYear: 2026,
          onComplete: (termName) async => selectedTerm = termName,
        ),
      ),
    );

    expect(find.text('2026年度'), findsOneWidget);
    expect(find.text('通年'), findsOneWidget);

    await tester.tap(find.text('前期'));
    await tester.tap(find.text('この期間で始める'));
    await tester.pumpAndSettle();

    expect(selectedTerm, '前期');
  });

  testWidgets('can defer the choice and continue with the annual term', (
    tester,
  ) async {
    String? selectedTerm;

    await tester.pumpWidget(
      MaterialApp(
        home: FirstLaunchTermSetupScreen(
          schoolYear: 2026,
          onComplete: (termName) async => selectedTerm = termName,
        ),
      ),
    );

    await tester.tap(find.text('あとで決める（通年で始める）'));
    await tester.pumpAndSettle();

    expect(selectedTerm, '通年');
  });
}
