import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/data/repository/lesson_repository.dart';
import 'package:my_app/screens/settings_screen.dart';

void main() {
  setUp(() {
    LessonRepository.clearHomeRegistrationFlowHiddenCache();
    LessonRepository.clearDailyMaxPeriodsCache();
  });

  testWidgets('設定画面の登録案内は非表示・再表示を切り替えられる', (tester) async {
    Future<void> pumpSettings({Key? key}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(key: key, onSelectTab: (_) {}, refreshToken: 0),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpSettings();
    expect(find.text('初期設定'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('初期設定'),
        matching: find.byType(TextButton),
      ),
      findsNothing,
    );

    await tester.tap(find.text('表示しない'));
    await tester.pumpAndSettle();
    expect(find.text('初期設定'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('初期設定'),
        matching: find.byType(TextButton),
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpSettings(key: const ValueKey('recreated'));
    expect(find.text('初期設定'), findsOneWidget);

    await tester.tap(find.text('初期設定'));
    await tester.pumpAndSettle();
    expect(find.text('初期設定'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('初期設定'),
        matching: find.byType(TextButton),
      ),
      findsNothing,
    );
  });

  testWidgets('設定タブ画面から最大授業数の設定画面へ遷移して保存できる', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: SettingsScreen(onSelectTab: (_) {}, refreshToken: 0)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('1日の最大授業数を設定'));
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
