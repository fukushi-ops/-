import 'package:isar_community/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'isar_models.dart';

class IsarService {
  static Isar? _instance; //staticを使うことで、クラス全体で共有されるインスタンスを保持することができます。

  static Future<Isar> open({String? directory}) async {
    final isar = _instance;
    if (isar != null && isar.isOpen) {
      return isar;
    }

    final directoryPath =
        directory ?? (await getApplicationDocumentsDirectory()).path;
    _instance = await Isar.open([
      AcademicTermSchema,
      CourseEntitySchema,
      SubjectEntitySchema,
      LessonEntitySchema,
      TaskEntitySchema,
      TaskArtifactEntitySchema,
      AttendanceEntitySchema,
      AppSettingsSchema,
      CalendarEventEntitySchema,
    ], directory: directoryPath);
    return _instance!;
  }

  static Future<void> close() async {
    final isar = _instance;
    if (isar != null && isar.isOpen) {
      await isar.close();
    }
    _instance = null;
  }

  static Isar get instance {
    final isar = _instance;
    if (isar == null || !isar.isOpen) {
      throw StateError('Isarが開かれていません。IsarService.open()を呼び出してから使用してください。');
    }
    return isar;
  }
}
