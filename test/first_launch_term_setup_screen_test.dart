import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/screens/first_launch_term_setup_screen.dart';

void main() {
  testWidgets('starts with the annual term and confirms the selected term', (
    tester,
  ) async {
    int? selectedSchoolYear;
    String? selectedTerm;

    await tester.pumpWidget(
      MaterialApp(
        home: FirstLaunchTermSetupScreen(
          schoolYear: 2026,
          onComplete: (schoolYear, termName) async {
            selectedSchoolYear = schoolYear;
            selectedTerm = termName;
          },
        ),
      ),
    );

    expect(find.text('2026'), findsOneWidget);
    expect(find.text('通年'), findsOneWidget);

    await tester.tap(find.text('前期'));
    await tester.tap(find.text('この期間で始める'));
    await tester.pumpAndSettle();

    expect(selectedTerm, '前期');
    expect(selectedSchoolYear, 2026);
  });

  testWidgets('can defer the choice and continue with the annual term', (
    tester,
  ) async {
    String? selectedTerm;

    await tester.pumpWidget(
      MaterialApp(
        home: FirstLaunchTermSetupScreen(
          schoolYear: 2026,
          onComplete: (_, termName) async => selectedTerm = termName,
        ),
      ),
    );

    await tester.tap(find.text('あとで決める（通年で始める）'));
    await tester.pumpAndSettle();

    expect(selectedTerm, '通年');
  });

  testWidgets('can specify a custom school year and term name', (tester) async {
    int? selectedSchoolYear;
    String? selectedTerm;

    await tester.pumpWidget(
      MaterialApp(
        home: FirstLaunchTermSetupScreen(
          schoolYear: 2026,
          onComplete: (schoolYear, termName) async {
            selectedSchoolYear = schoolYear;
            selectedTerm = termName;
          },
        ),
      ),
    );

    await tester.enterText(find.byType(TextField).first, '2027');
    await tester.tap(find.text('カスタム'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '1年後期');
    await tester.tap(find.text('この期間で始める'));
    await tester.pumpAndSettle();

    expect(selectedSchoolYear, 2027);
    expect(selectedTerm, '1年後期');
  });
}
