import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/data/data_main/isar_models.dart';
import 'package:my_app/data/data_main/isar_service.dart';
import 'package:my_app/data/repository/subject_repository.dart';
import 'package:my_app/screens/subject/subject_registration_screen.dart';

void main() {
  late Directory databaseDirectory;
  late int termId;

  setUpAll(() async {
    databaseDirectory = await Directory.systemTemp.createTemp(
      'subject-registration-test-',
    );
    final isar = await IsarService.open(directory: databaseDirectory.path);
    final term = AcademicTerm()
      ..schoolYear = 2027
      ..termName = '前期';
    await isar.writeTxn(() => isar.academicTerms.put(term));
    termId = term.id;
  });

  tearDownAll(() async {
    await IsarService.close();
    await databaseDirectory.delete(recursive: true);
  });

  testWidgets('科目を編集し、使用中の削除を拒否してから削除できる', (tester) async {
    await SubjectRepository.add(termId: termId, name: '数学');
    final course = CourseEntity()
      ..termId = termId
      ..name = '数学';
    final task = TaskEntity()
      ..termId = termId
      ..title = '計算問題'
      ..subject = '数学'
      ..deadline = '2027-06-01';
    final isar = IsarService.instance;
    await isar.writeTxn(() async {
      await isar.courseEntitys.put(course);
      await isar.taskEntitys.put(task);
    });

    await tester.pumpWidget(
      MaterialApp(home: SubjectRegistrationScreen(termId: termId)),
    );
    await tester.pumpAndSettle();
    expect(find.text('数学'), findsOneWidget);

    await tester.tap(find.byTooltip('科目名を編集'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '算数');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(find.text('算数'), findsOneWidget);
    expect((await isar.courseEntitys.get(course.id))?.name, '算数');
    expect((await isar.taskEntitys.get(task.id))?.subject, '算数');

    await tester.tap(find.byTooltip('科目を削除'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '削除'));
    await tester.pumpAndSettle();
    expect(find.textContaining('授業で使用中の科目'), findsOneWidget);
    expect(find.text('算数'), findsOneWidget);

    await isar.writeTxn(() async {
      await isar.courseEntitys.delete(course.id);
      await isar.taskEntitys.delete(task.id);
    });
    await tester.pump(const Duration(seconds: 5));

    await tester.tap(find.byTooltip('科目を削除'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '削除'));
    await tester.pumpAndSettle();
    expect(find.text('算数'), findsNothing);
    expect(await SubjectRepository.load(termId: termId), isEmpty);
  });
}
