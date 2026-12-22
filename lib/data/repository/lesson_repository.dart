import 'package:isar_community/isar.dart';
import 'dart:convert';

import '../../screens/class/lesson_data.dart';
import '../data_main/isar_models.dart';
import '../data_main/isar_service.dart';

class LessonRepository {
  static const defaultDailyMaxPeriods = 6;
  static const maxDailyMaxPeriods = 12;

  static int? _activeTermId;
  static String? _activeTermName;
  static bool? _homeRegistrationFlowHidden;
  static int? _dailyMaxPeriods;
  static bool? _initialSetupCompleted;
  static List<String>? _activeWeekdays;
  static Map<int, String>? _periodTimes;

  static int get dailyMaxPeriods => _dailyMaxPeriods ?? defaultDailyMaxPeriods;

  static Future<int> loadDailyMaxPeriods() async {
    if (_dailyMaxPeriods != null) return _dailyMaxPeriods!;

    final settings = await IsarService.instance.appSettings.get(1);
    final savedCount = settings?.dailyMaxPeriods;
    _dailyMaxPeriods =
        savedCount != null &&
            savedCount >= 1 &&
            savedCount <= maxDailyMaxPeriods
        ? savedCount
        : defaultDailyMaxPeriods;
    return _dailyMaxPeriods!;
  }

  static Future<void> saveDailyMaxPeriods(int count) async {
    if (count < 1 || count > maxDailyMaxPeriods) {
      throw ArgumentError.value(
        count,
        'count',
        '1〜$maxDailyMaxPeriodsの範囲で指定してください。',
      );
    }

    _dailyMaxPeriods = count;
    try {
      final isar = IsarService.instance;
      await isar.writeTxn(() async {
        final settings =
            await isar.appSettings.get(1) ?? (AppSettings()..id = 1);
        settings.dailyMaxPeriods = count;
        await isar.appSettings.put(settings);
      });
    } on StateError {
      // 起動前のウィジェットテストでは、画面状態をキャッシュで保持する。
    }
  }

  static void clearDailyMaxPeriodsCache() {
    _dailyMaxPeriods = null;
  }

  static Future<bool> loadInitialSetupCompleted() async {
    if (_initialSetupCompleted != null) return _initialSetupCompleted!;
    try {
      final settings = await IsarService.instance.appSettings.get(1);
      _initialSetupCompleted = settings?.initialSetupCompleted ?? false;
    } on StateError {
      _initialSetupCompleted = false;
    }
    return _initialSetupCompleted!;
  }

  static Future<void> saveInitialSetupCompleted(bool completed) async {
    _initialSetupCompleted = completed;
    final isar = IsarService.instance;
    await isar.writeTxn(() async {
      final settings = await isar.appSettings.get(1) ?? (AppSettings()..id = 1);
      settings.initialSetupCompleted = completed;
      await isar.appSettings.put(settings);
    });
  }

  static Future<List<String>> loadActiveWeekdays() async {
    if (_activeWeekdays != null) return List<String>.of(_activeWeekdays!);
    try {
      final settings = await IsarService.instance.appSettings.get(1);
      try {
        final decoded = jsonDecode(
          settings?.activeWeekdaysJson ?? '["月","火","水","木","金","土","日"]',
        );
        if (decoded is List) {
          _activeWeekdays = decoded
              .whereType<String>()
              .where(
                (day) =>
                    const ['月', '火', '水', '木', '金', '土', '日'].contains(day),
              )
              .toList();
        }
      } on FormatException {
        _activeWeekdays = null;
      }
    } on StateError {
      _activeWeekdays = null;
    }
    _activeWeekdays ??= const ['月', '火', '水', '木', '金', '土', '日'];
    return List<String>.of(_activeWeekdays!);
  }

  static Future<void> saveActiveWeekdays(List<String> weekdays) async {
    if (weekdays.isEmpty) {
      throw ArgumentError.value(weekdays, 'weekdays', '曜日を1つ以上選択してください。');
    }
    const order = ['月', '火', '水', '木', '金', '土', '日'];
    _activeWeekdays = order.where(weekdays.contains).toList();
    final isar = IsarService.instance;
    await isar.writeTxn(() async {
      final settings = await isar.appSettings.get(1) ?? (AppSettings()..id = 1);
      settings.activeWeekdaysJson = jsonEncode(_activeWeekdays);
      await isar.appSettings.put(settings);
    });
  }

  static Future<Map<int, String>> loadPeriodTimes() async {
    if (_periodTimes != null) return Map<int, String>.of(_periodTimes!);
    _periodTimes = {};
    try {
      final settings = await IsarService.instance.appSettings.get(1);
      try {
        final decoded = jsonDecode(settings?.periodTimesJson ?? '{}');
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final period = int.tryParse(entry.key.toString());
            if (period != null && entry.value is String) {
              _periodTimes![period] = entry.value as String;
            }
          }
        }
      } on FormatException {
        _periodTimes = {};
      }
    } on StateError {
      _periodTimes = {};
    }
    return Map<int, String>.of(_periodTimes!);
  }

  static Future<void> savePeriodTimes(Map<int, String> periodTimes) async {
    _periodTimes = Map<int, String>.of(periodTimes);
    final isar = IsarService.instance;
    await isar.writeTxn(() async {
      final settings = await isar.appSettings.get(1) ?? (AppSettings()..id = 1);
      settings.periodTimesJson = jsonEncode(
        periodTimes.map((key, value) => MapEntry(key.toString(), value)),
      );
      await isar.appSettings.put(settings);
    });
  }

  static Future<bool> loadHomeRegistrationFlowHidden() async {
    if (_homeRegistrationFlowHidden != null) {
      return _homeRegistrationFlowHidden!;
    }

    final settings = await IsarService.instance.appSettings.get(1);
    _homeRegistrationFlowHidden = settings?.homeRegistrationFlowHidden ?? false;
    return _homeRegistrationFlowHidden!;
  }

  static Future<void> saveHomeRegistrationFlowHidden(bool hidden) async {
    _homeRegistrationFlowHidden = hidden;
    try {
      final isar = IsarService.instance;
      await isar.writeTxn(() async {
        final settings =
            await isar.appSettings.get(1) ?? (AppSettings()..id = 1);
        settings.homeRegistrationFlowHidden = hidden;
        await isar.appSettings.put(settings);
      });
    } on StateError {
      // 起動前のウィジェットテストでは、画面状態をキャッシュで保持する。
    }
  }

  static void clearHomeRegistrationFlowHiddenCache() {
    _homeRegistrationFlowHidden = null;
  }

  static int get activeTermId {
    final id = _activeTermId;
    if (id == null) {
      throw StateError('授業データが初期化されていません。');
    }
    return id;
  }

  static int? get maybeActiveTermId => _activeTermId;

  static String? get activeTermName => _activeTermName;

  static Future<int> ensureTerm({
    required int schoolYear,
    required String termName,
  }) async {
    final isar = IsarService.instance;

    final settings = await isar.appSettings.get(1);
    final selectedTermId = settings?.selectedTermId;
    if (selectedTermId != null) {
      final selectedTerm = await isar.academicTerms.get(selectedTermId);
      if (selectedTerm != null) {
        _activeTermId = selectedTerm.id;
        _activeTermName = selectedTerm.termName;
        return selectedTerm.id;
      }
    }

    final term = await isar.academicTerms
        .filter()
        .schoolYearEqualTo(schoolYear)
        .termNameEqualTo(termName)
        .findFirst();

    final activeTerm =
        term ??
        (AcademicTerm()
          ..schoolYear = schoolYear
          ..termName = termName);

    await isar.writeTxn(() async {
      if (term == null) {
        await isar.academicTerms.put(activeTerm);
      }

      final settings = await isar.appSettings.get(1) ?? (AppSettings()..id = 1);
      settings.selectedTermId = activeTerm.id;
      await isar.appSettings.put(settings);
    });

    _activeTermId = activeTerm.id;
    _activeTermName = activeTerm.termName;
    return activeTerm.id;
  }

  static Future<List<AcademicTerm>> loadTerms() async {
    final terms = await IsarService.instance.academicTerms.where().findAll();
    terms.sort((a, b) {
      final yearOrder = b.schoolYear.compareTo(a.schoolYear);
      return yearOrder != 0 ? yearOrder : a.termName.compareTo(b.termName);
    });
    return terms;
  }

  static Future<void> deleteTerm({required int termId}) async {
    final isar = IsarService.instance;
    await isar.writeTxn(() async {
      final settings = await isar.appSettings.get(1);
      if (settings?.selectedTermId == termId) {
        throw StateError('使用中の学期は削除できません。先に別の学期へ切り替えてください。');
      }

      final term = await isar.academicTerms.get(termId);
      if (term == null) {
        throw StateError('削除対象の学期が見つかりません。');
      }

      final courses = await isar.courseEntitys
          .filter()
          .termIdEqualTo(termId)
          .findAll();
      final courseIds = courses.map((course) => course.id).toSet();
      final lessonIds = <int>[];
      for (final course in courses) {
        final lessons = await isar.lessonEntitys
            .filter()
            .courseIdEqualTo(course.id)
            .findAll();
        lessonIds.addAll(lessons.map((lesson) => lesson.id));
        if (lessons.isNotEmpty) {
          await isar.lessonEntitys.deleteAll(
            lessons.map((lesson) => lesson.id).toList(),
          );
        }

        final attendance = await isar.attendanceEntitys
            .filter()
            .courseIdEqualTo(course.id)
            .findAll();
        if (attendance.isNotEmpty) {
          await isar.attendanceEntitys.deleteAll(
            attendance.map((record) => record.id).toList(),
          );
        }
      }

      final orphanedAttendance = await isar.attendanceEntitys.where().findAll();
      final orphanedRecords = orphanedAttendance
          .where(
            (record) =>
                courseIds.contains(record.courseId) ||
                lessonIds.contains(record.lessonId),
          )
          .toList();
      if (orphanedRecords.isNotEmpty) {
        await isar.attendanceEntitys.deleteAll(
          orphanedRecords.map((record) => record.id).toList(),
        );
      }

      final tasks = await isar.taskEntitys
          .filter()
          .termIdEqualTo(termId)
          .findAll();
      for (final task in tasks) {
        final artifacts = await isar.taskArtifactEntitys
            .filter()
            .taskIdEqualTo(task.id)
            .findAll();
        if (artifacts.isNotEmpty) {
          await isar.taskArtifactEntitys.deleteAll(
            artifacts.map((artifact) => artifact.id).toList(),
          );
        }
      }

      final subjects = await isar.subjectEntitys
          .filter()
          .termIdEqualTo(termId)
          .findAll();
      if (subjects.isNotEmpty) {
        await isar.subjectEntitys.deleteAll(
          subjects.map((subject) => subject.id).toList(),
        );
      }
      if (courses.isNotEmpty) {
        await isar.courseEntitys.deleteAll(courseIds.toList());
      }
      if (tasks.isNotEmpty) {
        await isar.taskEntitys.deleteAll(tasks.map((task) => task.id).toList());
      }
      await isar.academicTerms.delete(termId);
    });
  }

  static Future<bool> termExists({
    required int schoolYear,
    required String termName,
  }) async {
    return await IsarService.instance.academicTerms
            .filter()
            .schoolYearEqualTo(schoolYear)
            .termNameEqualTo(termName.trim())
            .findFirst() !=
        null;
  }

  static Future<bool> hasTermData({required int termId}) async {
    final isar = IsarService.instance;
    final course = await isar.courseEntitys
        .filter()
        .termIdEqualTo(termId)
        .findFirst();
    if (course != null) return true;

    final task = await isar.taskEntitys
        .filter()
        .termIdEqualTo(termId)
        .findFirst();
    if (task != null) return true;

    final subject = await isar.subjectEntitys
        .filter()
        .termIdEqualTo(termId)
        .findFirst();
    return subject != null;
  }

  static Future<AcademicTerm> createTerm({
    required int schoolYear,
    required String termName,
    required bool moveExistingData,
  }) async {
    final normalizedName = termName.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError.value(termName, 'termName', '期間名を入力してください。');
    }
    if (await termExists(schoolYear: schoolYear, termName: normalizedName)) {
      throw StateError('同じ年度に同じ期間名がすでに登録されています。');
    }

    final sourceTermId = moveExistingData ? activeTermId : null;
    final isar = IsarService.instance;
    final term = AcademicTerm()
      ..schoolYear = schoolYear
      ..termName = normalizedName;

    await isar.writeTxn(() async {
      await isar.academicTerms.put(term);

      if (sourceTermId != null) {
        final courses = await isar.courseEntitys
            .filter()
            .termIdEqualTo(sourceTermId)
            .findAll();
        for (final course in courses) {
          course.termId = term.id;
        }
        if (courses.isNotEmpty) await isar.courseEntitys.putAll(courses);

        final tasks = await isar.taskEntitys
            .filter()
            .termIdEqualTo(sourceTermId)
            .findAll();
        for (final task in tasks) {
          task.termId = term.id;
        }
        if (tasks.isNotEmpty) await isar.taskEntitys.putAll(tasks);

        final subjects = await isar.subjectEntitys
            .filter()
            .termIdEqualTo(sourceTermId)
            .findAll();
        for (final subject in subjects) {
          subject.termId = term.id;
        }
        if (subjects.isNotEmpty) await isar.subjectEntitys.putAll(subjects);
      }

      final settings = await isar.appSettings.get(1) ?? (AppSettings()..id = 1);
      settings.selectedTermId = term.id;
      await isar.appSettings.put(settings);
    });

    _activeTermId = term.id;
    _activeTermName = term.termName;
    return term;
  }

  static Future<void> selectTerm({required int termId}) async {
    final isar = IsarService.instance;
    final term = await isar.academicTerms.get(termId);
    if (term == null) {
      throw StateError('切り替え先の期間が見つかりません。');
    }

    await isar.writeTxn(() async {
      final settings = await isar.appSettings.get(1) ?? (AppSettings()..id = 1);
      settings.selectedTermId = termId;
      await isar.appSettings.put(settings);
    });

    _activeTermId = term.id;
    _activeTermName = term.termName;
  }

  static Future<AcademicTerm?> loadActiveTerm() async {
    final id = _activeTermId;
    if (id == null) return null;
    return IsarService.instance.academicTerms.get(id);
  }

  static Future<void> saveActiveTermDates({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    if (endDate.isBefore(startDate)) {
      throw ArgumentError.value(endDate, 'endDate', '終了日は開始日より後に設定してください。');
    }
    final id = activeTermId;
    final isar = IsarService.instance;
    await isar.writeTxn(() async {
      final term = await isar.academicTerms.get(id);
      if (term == null) {
        throw StateError('現在の学期が見つかりません。');
      }
      term.startDate = startDate;
      term.endDate = endDate;
      await isar.academicTerms.put(term);
    });
  }

  static Future<Map<String, List<Lesson>>> loadLessons({
    required int termId,
  }) async {
    final isar = IsarService.instance;
    final lessonsByDay = {
      '月': <Lesson>[],
      '火': <Lesson>[],
      '水': <Lesson>[],
      '木': <Lesson>[],
      '金': <Lesson>[],
      '土': <Lesson>[],
      '日': <Lesson>[],
    };

    final courses = await isar.courseEntitys
        .filter()
        .termIdEqualTo(termId)
        .findAll();

    for (final course in courses) {
      final lessons = await isar.lessonEntitys
          .filter()
          .courseIdEqualTo(course.id)
          .findAll();

      for (final lesson in lessons) {
        final dayLessons = lessonsByDay[lesson.weekday];
        if (dayLessons == null) {
          throw StateError('登録されていない曜日です: ${lesson.weekday}');
        }

        dayLessons.add(
          Lesson(
            name: course.name,
            room: lesson.room,
            periodNumber: lesson.periodNumber,
            colorValue: lesson.colorValue,
            memo: lesson.memo,
            teacher: lesson.teacher,
            belongings: lesson.belongings,
            courseId: course.id,
            lessonId: lesson.id,
          ),
        );
      }
    }

    return lessonsByDay;
  }

  static Future<Lesson> addLesson({
    required int termId,
    required String weekday,
    required Lesson lesson,
  }) async {
    final isar = IsarService.instance;
    late CourseEntity course;
    late LessonEntity lessonEntity;

    await isar.writeTxn(() async {
      course = CourseEntity()
        ..termId = termId
        ..name = lesson.name;
      await isar.courseEntitys.put(course);

      lessonEntity = LessonEntity()
        ..courseId = course.id
        ..weekday = weekday
        ..room = lesson.room
        ..periodNumber = lesson.periodNumber
        ..colorValue = lesson.colorValue
        ..memo = lesson.memo
        ..teacher = lesson.teacher
        ..belongings = lesson.belongings;
      await isar.lessonEntitys.put(lessonEntity);
    });

    return Lesson(
      name: lesson.name,
      room: lesson.room,
      periodNumber: lesson.periodNumber,
      colorValue: lesson.colorValue,
      memo: lesson.memo,
      teacher: lesson.teacher,
      belongings: lesson.belongings,
      courseId: course.id,
      lessonId: lessonEntity.id,
    );
  }

  static Future<List<LessonImport>> addLessons({
    required int termId,
    required List<LessonImport> lessons,
  }) async {
    final isar = IsarService.instance;
    final savedLessons = <LessonImport>[];

    await isar.writeTxn(() async {
      for (final item in lessons) {
        final course = CourseEntity()
          ..termId = termId
          ..name = item.lesson.name;
        await isar.courseEntitys.put(course);

        final lessonEntity = LessonEntity()
          ..courseId = course.id
          ..weekday = item.weekday
          ..room = item.lesson.room
          ..periodNumber = item.lesson.periodNumber
          ..colorValue = item.lesson.colorValue
          ..memo = item.lesson.memo
          ..teacher = item.lesson.teacher
          ..belongings = item.lesson.belongings;
        await isar.lessonEntitys.put(lessonEntity);

        savedLessons.add(
          LessonImport(
            weekday: item.weekday,
            lesson: Lesson(
              name: item.lesson.name,
              room: item.lesson.room,
              periodNumber: item.lesson.periodNumber,
              colorValue: item.lesson.colorValue,
              memo: item.lesson.memo,
              teacher: item.lesson.teacher,
              belongings: item.lesson.belongings,
              courseId: course.id,
              lessonId: lessonEntity.id,
            ),
          ),
        );
      }
    });

    return savedLessons;
  }

  static Future<void> updateLesson({
    required String weekday,
    required Lesson lesson,
  }) async {
    final courseId = lesson.courseId;
    final lessonId = lesson.lessonId;
    if (courseId == null || lessonId == null) {
      throw StateError('更新対象の授業IDがありません。');
    }

    final isar = IsarService.instance;
    await isar.writeTxn(() async {
      final course = await isar.courseEntitys.get(courseId);
      final lessonEntity = await isar.lessonEntitys.get(lessonId);

      if (course == null ||
          lessonEntity == null ||
          lessonEntity.courseId != courseId) {
        throw StateError('更新対象の授業が見つかりません。');
      }

      course.name = lesson.name;
      lessonEntity
        ..weekday = weekday
        ..room = lesson.room
        ..periodNumber = lesson.periodNumber
        ..colorValue = lesson.colorValue
        ..memo = lesson.memo
        ..teacher = lesson.teacher
        ..belongings = lesson.belongings;

      await isar.courseEntitys.put(course);
      await isar.lessonEntitys.put(lessonEntity);
    });
  }

  static Future<void> updateLessonPeriods({
    required String weekday,
    required List<Lesson> lessons,
  }) async {
    await updateWeeklyLessonPeriods(lessonsByDay: {weekday: lessons});
  }

  static Future<void> updateWeeklyLessonPeriods({
    required Map<String, List<Lesson>> lessonsByDay,
  }) async {
    final isar = IsarService.instance;
    await isar.writeTxn(() async {
      final entities = <LessonEntity>[];
      for (final entry in lessonsByDay.entries) {
        for (final lesson in entry.value) {
          final courseId = lesson.courseId;
          final lessonId = lesson.lessonId;
          if (courseId == null || lessonId == null) {
            throw StateError('更新対象の授業IDがありません。');
          }

          final course = await isar.courseEntitys.get(courseId);
          final lessonEntity = await isar.lessonEntitys.get(lessonId);
          if (course == null ||
              lessonEntity == null ||
              lessonEntity.courseId != courseId) {
            throw StateError('更新対象の授業が見つかりません。');
          }

          lessonEntity
            ..weekday = entry.key
            ..periodNumber = lesson.periodNumber;
          entities.add(lessonEntity);
        }
      }

      if (entities.isNotEmpty) {
        await isar.lessonEntitys.putAll(entities);
      }
    });
  }

  static Future<void> deleteLesson({required Lesson lesson}) async {
    final courseId = lesson.courseId;
    final lessonId = lesson.lessonId;
    if (courseId == null || lessonId == null) {
      throw StateError('削除対象の授業IDがありません。');
    }

    final isar = IsarService.instance;
    await isar.writeTxn(() async {
      final course = await isar.courseEntitys.get(courseId);
      final lessonEntity = await isar.lessonEntitys.get(lessonId);

      if (course == null ||
          lessonEntity == null ||
          lessonEntity.courseId != courseId) {
        throw StateError('削除対象の授業が見つかりません。');
      }

      final attendance = await isar.attendanceEntitys
          .filter()
          .lessonIdEqualTo(lessonId)
          .findAll();
      if (attendance.isNotEmpty) {
        await isar.attendanceEntitys.deleteAll(
          attendance.map((record) => record.id).toList(),
        );
      }
      await isar.lessonEntitys.delete(lessonId);
      await isar.courseEntitys.delete(courseId);

      final remainingCourses = await isar.courseEntitys
          .filter()
          .termIdEqualTo(course.termId)
          .findAll();
      final remainingTasks = await isar.taskEntitys
          .filter()
          .termIdEqualTo(course.termId)
          .findAll();
      if (!remainingCourses.any((item) => item.name == course.name) &&
          !remainingTasks.any((item) => item.subject == course.name)) {
        final subjects = await isar.subjectEntitys
            .filter()
            .termIdEqualTo(course.termId)
            .findAll();
        final unusedSubjects = subjects
            .where((subject) => subject.name == course.name)
            .toList();
        if (unusedSubjects.isNotEmpty) {
          await isar.subjectEntitys.deleteAll(
            unusedSubjects.map((subject) => subject.id).toList(),
          );
        }
      }
    });
  }
}
