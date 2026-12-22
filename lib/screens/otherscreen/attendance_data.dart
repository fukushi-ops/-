import 'package:my_app/data/repository/attendance_repository.dart';

import '../class/lesson_data.dart';

enum AttendanceStatus { absent, earlyLeave, excused }

extension AttendanceStatusLabel on AttendanceStatus {
  String get label {
    switch (this) {
      case AttendanceStatus.absent:
        return '欠席';
      case AttendanceStatus.earlyLeave:
        return '早退';
      case AttendanceStatus.excused:
        return '公欠';
    }
  }
}

class AttendanceStorage {
  static Map<String, AttendanceStatus> _statuses = {};

  static AttendanceStatus? statusFor(DateTime date, Lesson lesson) {
    return _statuses[_recordKey(date, lesson)];
  }

  static List<AttendanceLog> recordsForLesson(Lesson lesson) {
    final lessonId = lesson.lessonId;
    if (lessonId == null) return const [];

    return [
      for (final entry in _statuses.entries)
        if (entry.key.endsWith(':$lessonId'))
          AttendanceLog(
            date: DateTime.parse(entry.key.substring(0, 10)),
            lesson: lesson,
            status: entry.value,
          ),
    ]..sort((a, b) => b.date.compareTo(a.date));
  }

  static Future<void> load() async {
    final records = await AttendanceRepository.load();

    _statuses = {};
    for (final record in records) {
      final status = switch (record.status) {
        'absent' => AttendanceStatus.absent,
        'earlyLeave' => AttendanceStatus.earlyLeave,
        'excused' => AttendanceStatus.excused,
        _ => null,
      };
      if (status != null) {
        _statuses['${record.date}:${record.lessonId}'] = status;
      }
    }
  }

  static Future<void> setStatus(
    DateTime date,
    Lesson lesson,
    AttendanceStatus? status,
  ) async {
    final key = _recordKey(date, lesson);
    final previousStatus = _statuses[key];

    if (status == null) {
      _statuses.remove(key);
    } else {
      _statuses[key] = status;
    }

    try {
      await AttendanceRepository.setStatus(
        date: date,
        lesson: lesson,
        status: status?.name,
      );
    } on Exception {
      if (previousStatus == null) {
        _statuses.remove(key);
      } else {
        _statuses[key] = previousStatus;
      }
      rethrow;
    }
  }

  static String _recordKey(DateTime date, Lesson lesson) {
    final lessonId = lesson.lessonId;
    if (lessonId == null) {
      throw StateError('授業のIDがないため出席状況を特定できません。');
    }
    final dateKey =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return '$dateKey:$lessonId';
  }
}

class AttendanceLog {
  const AttendanceLog({
    required this.date,
    required this.lesson,
    required this.status,
  });

  final DateTime date;
  final Lesson lesson;
  final AttendanceStatus status;
}
