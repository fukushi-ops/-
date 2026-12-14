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
    await tester.pumpWidget(MaterialApp(home: const ClassScreen()));
    await tester.pumpAndSettle();
    expect(find.text('時間割'), findsOneWidget);
    await tester.tap(find.text('日別表示'));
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
    expect(find.byType(Dismissible), findsNothing);
  });

  testWidgets('日別表示で授業と空きコマを長押しして削除確認できる', (tester) async {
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
    await tester.tap(find.text('日別表示'));
    await tester.pumpAndSettle();

    expect(find.text('山田先生'), findsOneWidget);
    expect(find.text('ノートを持参'), findsOneWidget);
    expect(find.text('教科書、筆箱'), findsOneWidget);
    final lessonCard = find.ancestor(
      of: find.text('数学'),
      matching: find.byType(Card),
    );
    expect(tester.widget<Card>(lessonCard).color, isNull);

    await tester.longPress(find.text('数学'));
    await tester.pumpAndSettle();
    expect(find.text('授業を削除'), findsOneWidget);
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    expect(find.text('数学'), findsOneWidget);

    await tester.longPress(find.text('授業を登録'));
    await tester.pumpAndSettle();
    expect(find.text('空欄の限目を削除'), findsOneWidget);
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    expect(find.text('授業を登録'), findsOneWidget);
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
            widget.color == const Color(0xFFFFB74D).withValues(alpha: 0.18),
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

  testWidgets('週表示から曜日を選ぶと日別表示へ切り替わる', (tester) async {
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

    expect(find.text('週表示'), findsOneWidget);
    expect(find.text('火'), findsOneWidget);
    expect(find.text('火曜日'), findsNothing);
    expect(find.text('2限'), findsOneWidget);
    expect(find.text('数学'), findsOneWidget);
    expect(
      tester.getSize(find.byType(Table)).width,
      lessThanOrEqualTo(tester.view.physicalSize.width),
    );
    expect(
      tester.getTopLeft(find.text('月')).dy,
      tester.getTopLeft(find.text('火')).dy,
    );
    expect(
      tester.getTopLeft(find.text('時限')).dx,
      lessThan(tester.getTopLeft(find.text('月')).dx),
    );

    await tester.tap(find.text('火'));
    await tester.pumpAndSettle();

    expect(find.text('日別表示'), findsOneWidget);
    expect(find.text('火曜日'), findsOneWidget);
    expect(find.text('授業を登録'), findsOneWidget);
    expect(find.text('数学'), findsOneWidget);
  });
}
