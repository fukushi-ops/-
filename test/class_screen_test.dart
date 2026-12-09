import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/data/repository/lesson_repository.dart';
import 'package:my_app/screens/class/class_screen.dart';
import 'package:my_app/screens/class/lesson_data.dart';

void main() {
  setUp(() {
    LessonRepository.clearDailyMaxPeriodsCache();
    for (final lessons in LessonData.lessonsByDay.values) {
      lessons.clear();
    }
  });

  tearDown(() {
    LessonRepository.clearDailyMaxPeriodsCache();
  });

  testWidgets('設定したコマ数を各曜日の時間割に表示する', (tester) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await LessonRepository.saveDailyMaxPeriods(4);
    await tester.pumpWidget(
      MaterialApp(home: ClassScreen(onTermSelected: (_) async {})),
    );
    await tester.pumpAndSettle();

    for (final day in ['月', '火', '水', '木', '金', '土', '日']) {
      if (day != '月') {
        await tester.tap(find.text('$day曜日'));
        await tester.pumpAndSettle();
      }
      expect(find.text('授業を登録'), findsNWidgets(4), reason: '$day曜日');
    }

    await tester.tap(find.text('月曜日'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(find.text('授業を登録'), findsNWidgets(5));
    expect(find.byType(Dismissible), findsNWidgets(5));
  });
}
