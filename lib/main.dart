import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'screens/class/lesson_data.dart';
import 'screens/otherscreen/attendance_data.dart';
import 'screens/task/task_data.dart';
import 'screens/main_screen.dart';
import 'data/data_main/isar_service.dart';
import 'data/repository/lesson_repository.dart';
import 'data/repository/subject_repository.dart';
import 'data/repository/task_repository.dart';
import 'services/home_widget_service.dart';
import 'services/simple_notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await NotificationService.initialize();
  runApp(const MyApp());
}

Future<void> _initializeApp() async {
  await IsarService.open();
  await initializeDateFormatting('ja_JP');

  final now = DateTime.now();
  final schoolYear = now.month >= 4 ? now.year : now.year - 1;
  final termId = await LessonRepository.ensureTerm(
    schoolYear: schoolYear,
    termName: '通年',
  );
  await LessonRepository.loadDailyMaxPeriods();

  await SubjectRepository.importExisting(termId: termId);
  final loadedeLessons = await LessonRepository.loadLessons(termId: termId);
  for (final day in LessonData.lessonsByDay.keys) {
    LessonData.lessonsByDay[day]!.clear();
    LessonData.lessonsByDay[day]!.addAll(loadedeLessons[day]!);
  }
  TaskData.tasks = await TaskRepository.load(termId: termId);
  await NotificationService.syncTaskDeadlineNotifications(TaskData.tasks);
  TaskData.notifyChanged();
  await AttendanceStorage.load();
  HomeWidgetService.refreshInBackground();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      locale: const Locale('ja', 'JP'),
      supportedLocales: const [Locale('ja', 'JP')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const _AppStartup(),
    );
  }
}

class _AppStartup extends StatefulWidget {
  const _AppStartup();

  @override
  State<_AppStartup> createState() => _AppStartupState();
}

class _AppStartupState extends State<_AppStartup> {
  late Future<void> _initialization;

  @override
  void initState() {
    super.initState();
    _initialization = _initializeApp();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _StartupErrorScreen(
            error: snapshot.error!,
            onRetry: () {
              setState(() {
                _initialization = _initializeApp();
              });
            },
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return FutureBuilder<bool>(
          future: LessonRepository.loadInitialSetupCompleted(),
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            return MainScreen(
              userName: 'XXXさん',
              initialIndex: snapshot.data == true ? 0 : 4,
            );
          },
        );
      },
    );
  }
}

class _StartupErrorScreen extends StatelessWidget {
  const _StartupErrorScreen({required this.error, this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('アプリの準備またはデータの読み込みに失敗しました。'),
              const SizedBox(height: 8),
              Text(error.toString(), textAlign: TextAlign.center),
              if (onRetry != null) ...[
                const SizedBox(height: 16),
                ElevatedButton(onPressed: onRetry, child: const Text('再試行')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
