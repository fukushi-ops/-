import 'package:flutter/material.dart';

import 'class/class_screen.dart';
import 'home_screen.dart';
import 'class/lesson_data.dart';
import '../data/repository/lesson_repository.dart';
import '../data/repository/subject_repository.dart';
import '../data/repository/task_repository.dart';
import '../services/home_widget_service.dart';
import '../services/simple_notification_service.dart';
import 'task/assignment_screen.dart';
import 'task/task_data.dart';
import 'settings_screen.dart';
import 'otherscreen/attendance_screen.dart';

class MainScreen extends StatefulWidget {
  final String userName;
  final int initialIndex;

  const MainScreen({super.key, required this.userName, this.initialIndex = 0});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late int _selectedIndex;
  int _homeRefreshToken = 0;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    TaskData.changed.addListener(_refreshWidget);
    HomeWidgetService.refreshInBackground();
  }

  @override
  void dispose() {
    TaskData.changed.removeListener(_refreshWidget);
    super.dispose();
  }

  void _refreshWidget() => HomeWidgetService.refreshInBackground();

  void _selectTab(int index) {
    setState(() {
      _selectedIndex = index;
      _homeRefreshToken++;
    });
  }

  Future<void> _selectTerm(int termId) async {
    final lessonsByDay = await LessonRepository.loadLessons(termId: termId);
    final tasks = await TaskRepository.load(termId: termId);
    await SubjectRepository.importExisting(termId: termId);
    await LessonRepository.selectTerm(termId: termId);
    if (!mounted) return;

    setState(() {
      for (final day in LessonData.lessonsByDay.keys) {
        LessonData.lessonsByDay[day]!
          ..clear()
          ..addAll(lessonsByDay[day]!);
      }
      TaskData.tasks = tasks;
      TaskData.notifyChanged();
      _homeRefreshToken++;
    });

    try {
      await NotificationService.syncTaskDeadlineNotifications(tasks);
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('期間は切り替えましたが、締切通知の更新に失敗しました: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(
        userName: widget.userName,
        onTermSelected: _selectTerm,
        onSelectTab: _selectTab,
        refreshToken: _homeRefreshToken,
      ),
      ClassScreen(refreshToken: _homeRefreshToken, onTermSelected: _selectTerm),
      const AssignmentScreen(),
      const AttendanceScreen(),
      SettingsScreen(
        onSelectTab: _selectTab,
        refreshToken: _homeRefreshToken,
        onTermSelected: _selectTerm,
        onSetupCompleted: () {
          setState(() => _homeRefreshToken++);
        },
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: screens),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        type: BottomNavigationBarType.fixed,
        onTap: _selectTab,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'ホーム'),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month),
            label: '時間割',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.description), label: '課題'),
          BottomNavigationBarItem(
            icon: Icon(Icons.event_busy_outlined),
            label: '欠席記録',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings_outlined),
            label: '設定',
          ),
        ],
      ),
    );
  }
}
