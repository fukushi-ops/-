import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/screens/class/lesson_data.dart';
import 'package:my_app/screens/class/timetable_import_review_screen.dart';

void main() {
  testWidgets('読み取り結果の時限を編集して保存できる', (tester) async {
    LessonImport? savedLesson;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                final result = await Navigator.of(context)
                    .push<List<LessonImport>>(
                      MaterialPageRoute(
                        builder: (_) => TimetableImportReviewScreen(
                          lessons: [
                            LessonImport(
                              weekday: '月',
                              lesson: Lesson(
                                name: '数学',
                                room: '101',
                                periodNumber: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                savedLesson = result?.single;
              },
              child: const Text('読み取り結果を開く'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('読み取り結果を開く'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('period-number-0')), '4');
    await tester.tap(find.text('この内容で追加'));
    await tester.pumpAndSettle();

    expect(savedLesson?.lesson.periodNumber, 4);
  });

  testWidgets('科目が空の読み取り行は登録できない', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: TimetableImportReviewScreen(
          lessons: [
            LessonImport(
              weekday: '月',
              lesson: Lesson(name: '', room: '101', periodNumber: 1),
            ),
          ],
        ),
      ),
    );

    await tester.tap(find.text('この内容で追加'));
    await tester.pump();

    expect(find.text('科目が空の行があります。内容を確認してください。'), findsOneWidget);
  });

  testWidgets('教室は詳細から入力でき、空のままでも登録できる', (tester) async {
    LessonImport? savedLesson;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                final result = await Navigator.of(context)
                    .push<List<LessonImport>>(
                      MaterialPageRoute(
                        builder: (_) => TimetableImportReviewScreen(
                          lessons: [
                            LessonImport(
                              weekday: '月',
                              lesson: Lesson(
                                name: '数学',
                                room: '',
                                periodNumber: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                savedLesson = result?.single;
              },
              child: const Text('読み取り結果を開く'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('読み取り結果を開く'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));
    await tester.tap(find.text('詳細'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(3));

    await tester.tap(find.text('この内容で追加'));
    await tester.pumpAndSettle();

    expect(savedLesson?.lesson.room, '');
  });

  testWidgets('範囲外の時限は登録できない', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: TimetableImportReviewScreen(
          lessons: [
            LessonImport(
              weekday: '月',
              lesson: Lesson(name: '数学', room: '101', periodNumber: 1),
            ),
          ],
        ),
      ),
    );

    await tester.enterText(find.byKey(const ValueKey('period-number-0')), '13');
    await tester.tap(find.text('この内容で追加'));
    await tester.pump();

    expect(find.text('時限は1〜12の数字で入力してください。'), findsOneWidget);
  });
}
