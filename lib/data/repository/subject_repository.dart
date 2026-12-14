import 'package:isar_community/isar.dart';

import '../data_main/isar_models.dart';
import '../data_main/isar_service.dart';

class SubjectRepositoryException implements Exception {
  const SubjectRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SubjectRepository {
  static Future<List<String>> load({required int termId}) async {
    final entities = await IsarService.instance.subjectEntitys
        .filter()
        .termIdEqualTo(termId)
        .findAll();
    return entities.map((subject) => subject.name).toSet().toList()..sort();
  }

  static Future<bool> add({required int termId, required String name}) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError.value(name, 'name', '科目名を入力してください。');
    }

    final subjects = await load(termId: termId);
    if (subjects.contains(normalizedName)) return false;

    await ensureRegistered(termId: termId, names: [normalizedName]);
    return true;
  }

  static Future<void> rename({
    required int termId,
    required String oldName,
    required String newName,
  }) async {
    final normalizedName = newName.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError.value(newName, 'newName', '科目名を入力してください。');
    }
    if (normalizedName == oldName) return;

    final isar = IsarService.instance;
    await isar.writeTxn(() async {
      final subjects = await isar.subjectEntitys
          .filter()
          .termIdEqualTo(termId)
          .findAll();
      if (!subjects.any((subject) => subject.name == oldName)) {
        throw const SubjectRepositoryException('変更対象の科目が見つかりません。');
      }
      if (subjects.any((subject) => subject.name == normalizedName)) {
        throw const SubjectRepositoryException('同じ名前の科目がすでに登録されています。');
      }

      final courses = await isar.courseEntitys
          .filter()
          .termIdEqualTo(termId)
          .findAll();
      final renamedCourses = courses
          .where((course) => course.name == oldName)
          .toList();
      for (final course in renamedCourses) {
        course.name = normalizedName;
      }

      final tasks = await isar.taskEntitys
          .filter()
          .termIdEqualTo(termId)
          .findAll();
      final renamedTasks = tasks
          .where((task) => task.subject == oldName)
          .toList();
      for (final task in renamedTasks) {
        task.subject = normalizedName;
      }

      final renamedSubjects = subjects
          .where((subject) => subject.name == oldName)
          .toList();
      for (final subject in renamedSubjects) {
        subject.name = normalizedName;
      }

      if (renamedCourses.isNotEmpty) {
        await isar.courseEntitys.putAll(renamedCourses);
      }
      if (renamedTasks.isNotEmpty) {
        await isar.taskEntitys.putAll(renamedTasks);
      }
      await isar.subjectEntitys.putAll(renamedSubjects);
    });
  }

  static Future<void> delete({
    required int termId,
    required String name,
  }) async {
    final isar = IsarService.instance;
    await isar.writeTxn(() async {
      final courses = await isar.courseEntitys
          .filter()
          .termIdEqualTo(termId)
          .findAll();
      if (courses.any((course) => course.name == name)) {
        throw const SubjectRepositoryException(
          '授業で使用中の科目は削除できません。先に授業から変更してください。',
        );
      }

      final tasks = await isar.taskEntitys
          .filter()
          .termIdEqualTo(termId)
          .findAll();
      if (tasks.any((task) => task.subject == name)) {
        throw const SubjectRepositoryException(
          '課題で使用中の科目は削除できません。先に課題から変更してください。',
        );
      }

      final subjects = await isar.subjectEntitys
          .filter()
          .termIdEqualTo(termId)
          .findAll();
      final matchingSubjects = subjects
          .where((subject) => subject.name == name)
          .toList();
      if (matchingSubjects.isEmpty) {
        throw const SubjectRepositoryException('削除対象の科目が見つかりません。');
      }
      await isar.subjectEntitys.deleteAll(
        matchingSubjects.map((subject) => subject.id).toList(),
      );
    });
  }

  static Future<void> importExisting({required int termId}) async {
    final isar = IsarService.instance;
    final courses = await isar.courseEntitys
        .filter()
        .termIdEqualTo(termId)
        .findAll();
    final tasks = await isar.taskEntitys
        .filter()
        .termIdEqualTo(termId)
        .findAll();

    await ensureRegistered(
      termId: termId,
      names: [
        ...courses.map((course) => course.name),
        ...tasks.map((task) => task.subject),
      ],
    );
  }

  static Future<void> ensureRegistered({
    required int termId,
    required Iterable<String> names,
  }) async {
    final normalizedNames = names
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toSet();
    if (normalizedNames.isEmpty) return;

    final isar = IsarService.instance;
    final existing = await isar.subjectEntitys
        .filter()
        .termIdEqualTo(termId)
        .findAll();
    final existingNames = existing.map((subject) => subject.name).toSet();
    final missingNames = normalizedNames.difference(existingNames);
    if (missingNames.isEmpty) return;

    await isar.writeTxn(() async {
      await isar.subjectEntitys.putAll([
        for (final name in missingNames)
          SubjectEntity()
            ..termId = termId
            ..name = name,
      ]);
    });
  }
}
