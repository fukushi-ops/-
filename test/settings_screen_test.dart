import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/data/repository/lesson_repository.dart';
import 'package:my_app/screens/settings_screen.dart';

void main() {
  setUp(() {
    LessonRepository.clearHomeRegistrationFlowHiddenCache();
    LessonRepository.clearDailyMaxPeriodsCache();
  });

  testWidgets('設定画面に科目と最大授業数の項目が表示される', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          onSelectTab: (_) {},
          refreshToken: 0,
          onTermSelected: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('科目を登録'), findsOneWidget);
    expect(find.text('1日の最大授業数'), findsOneWidget);
  });

  testWidgets('設定タブ画面から最大授業数の設定画面へ遷移して保存できる', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          onSelectTab: (_) {},
          refreshToken: 0,
          onTermSelected: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('1日の最大授業数'));
    await tester.pumpAndSettle();
    expect(find.text('各曜日の時間割に表示するコマ数を設定します。'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('8コマ').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('現在：最大8コマ（全曜日共通）'), findsOneWidget);
    expect(LessonRepository.dailyMaxPeriods, 8);
  });
}
