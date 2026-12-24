import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/data/data_main/isar_models.dart';
import 'package:my_app/data/data_main/isar_service.dart';
import 'package:my_app/data/repository/lesson_repository.dart';
import 'package:my_app/screens/term/term_management_screen.dart';

void main() {
  late Directory databaseDirectory;
  late int currentTermId;
  late int courseId;
  late int subjectId;
  late int taskId;

  setUp(() async {
    databaseDirectory = await Directory.systemTemp.createTemp(
      'term-management-test-',
    );
    final isar = await IsarService.open(directory: databaseDirectory.path);
    final now = DateTime.now();
    final currentTerm = AcademicTerm()
      ..schoolYear = now.month >= 4 ? now.year : now.year - 1
      ..termName = '前期';
    await isar.writeTxn(() => isar.academicTerms.put(currentTerm));
    currentTermId = currentTerm.id;

    final course = CourseEntity()
      ..termId = currentTermId
      ..name = '数学';
    final subject = SubjectEntity()
      ..termId = currentTermId
      ..name = '数学';
    final task = TaskEntity()
      ..termId = currentTermId
      ..title = 'レポート'
      ..subject = '数学'
      ..deadline = '2030-07-01';
    await isar.writeTxn(() async {
      await isar.courseEntitys.put(course);
      await isar.subjectEntitys.put(subject);
      await isar.taskEntitys.put(task);
    });
    courseId = course.id;
    subjectId = subject.id;
    taskId = task.id;
  });

  tearDown(() async {
    await IsarService.close();
    await databaseDirectory.delete(recursive: true);
  });

  testWidgets('期間を追加しても既存データを移動せず、確認ダイアログを出さない', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                Navigator.push<int>(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        TermManagementScreen(currentTermId: currentTermId),
                  ),
                );
              },
              child: const Text('期間管理を開く'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('期間管理を開く'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('期間を追加'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) => widget is TextField && widget.decoration?.labelText == '年度',
      ),
      '2027',
    );
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == '期間名',
      ),
      '後期',
    );
    await tester.tap(find.widgetWithText(FilledButton, '作成'));
    await tester.pumpAndSettle();

    expect(find.text('現在のデータについて'), findsNothing);
    expect(find.text('まとめて移動'), findsNothing);

    final isar = IsarService.instance;
    expect((await isar.courseEntitys.get(courseId))?.termId, currentTermId);
    expect((await isar.subjectEntitys.get(subjectId))?.termId, currentTermId);
    expect((await isar.taskEntitys.get(taskId))?.termId, currentTermId);
    final addedTerm = (await LessonRepository.loadTerms()).firstWhere(
      (term) => term.termName == '後期',
    );
    expect(addedTerm.schoolYear, 2027);
  });
}
