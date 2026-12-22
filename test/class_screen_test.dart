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

  testWidgets('週表示に設定したコマ数と全曜日を表示する', (tester) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await LessonRepository.saveDailyMaxPeriods(4);
    await tester.pumpWidget(MaterialApp(home: const ClassScreen()));
    await tester.pumpAndSettle();
    expect(find.byTooltip('学年・学期を切り替える'), findsOneWidget);
    for (final day in ['月', '火', '水', '木', '金', '土', '日']) {
      expect(find.text(day), findsOneWidget);
    }
    expect(find.text('4'), findsOneWidget);
    expect(find.text('日別表示'), findsNothing);
    expect(find.byTooltip('全曜日に時限を追加'), findsNothing);
  });

  testWidgets('週表示で授業を長押しして削除確認できる', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await LessonRepository.saveDailyMaxPeriods(2);
    LessonData.lessonsByDay['月']!.add(
      Lesson(
        name: '数学',
        room: '101',
        periodNumber: 1,
        colorValue: 0xFFFFB74D,
        teacher: '山田先生',
        memo: 'ノートを持参',
        belongings: '教科書、筆箱',
      ),
    );
    await tester.pumpWidget(MaterialApp(home: const ClassScreen()));
    await tester.pumpAndSettle();

    expect(find.text('日別表示'), findsNothing);
    expect(find.text('数学'), findsOneWidget);

    await tester.longPress(find.text('数学'));
    await tester.pumpAndSettle();
    expect(find.text('授業を削除'), findsOneWidget);
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    expect(find.text('数学'), findsOneWidget);
  });

  testWidgets('週表示でも授業を長押しして削除確認できる', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await LessonRepository.saveDailyMaxPeriods(1);
    LessonData.lessonsByDay['火']!.add(
      Lesson(name: '英語', room: '202', periodNumber: 1, colorValue: 0xFFFFB74D),
    );
    await tester.pumpWidget(MaterialApp(home: const ClassScreen()));
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).color ==
                const Color(0xFFFFB74D).withValues(alpha: 0.18),
      ),
      findsOneWidget,
    );
    await tester.longPress(find.text('英語'));
    await tester.pumpAndSettle();
    expect(find.text('授業を削除'), findsOneWidget);
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    expect(find.text('英語'), findsOneWidget);
  });

  testWidgets('週表示から曜日別の直接編集と時限の並べ替えができる表示を行う', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await LessonRepository.saveDailyMaxPeriods(2);
    LessonData.lessonsByDay['火']!.add(
      Lesson(name: '数学', room: '101', periodNumber: 2),
    );

    await tester.pumpWidget(MaterialApp(home: const ClassScreen()));
    await tester.pumpAndSettle();

    expect(find.text('日別表示'), findsNothing);
    expect(find.text('週表示'), findsNothing);
    expect(find.text('火'), findsOneWidget);
    expect(find.text('火曜日'), findsNothing);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('数学'), findsOneWidget);
    expect(find.text('火曜日'), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.byTooltip('ドラッグして週全体の時限を並べ替え'), findsNWidgets(2));
  });
}
