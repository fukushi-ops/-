import 'package:flutter/material.dart';

import '../data/repository/lesson_repository.dart';
import '../data/repository/subject_repository.dart';
import '../widgets/active_term_action.dart';
import 'class/daily_max_periods_screen.dart';
import 'class/lesson_data.dart';
import 'subject/subject_registration_screen.dart';
import 'task/task_data.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.onSelectTab,
    required this.onTermSelected,
    required this.refreshToken,
  });

  final ValueChanged<int> onSelectTab;
  final Future<void> Function(int termId) onTermSelected;
  final int refreshToken;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late Future<List<String>> _subjectsFuture;
  bool _registrationFlowHidden = false;
  int _dailyMaxPeriods = LessonRepository.defaultDailyMaxPeriods;

  @override
  void initState() {
    super.initState();
    _refreshSubjects();
    _loadRegistrationFlowVisibility();
    _loadDailyMaxPeriods();
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _refreshSubjects();
    }
  }

  void _refreshSubjects() {
    final termId = LessonRepository.maybeActiveTermId;
    _subjectsFuture = termId == null
        ? Future.value(const <String>[])
        : SubjectRepository.load(termId: termId);
  }

  Future<void> _loadRegistrationFlowVisibility() async {
    try {
      final hidden = await LessonRepository.loadHomeRegistrationFlowHidden();
      if (!mounted) return;
      setState(() => _registrationFlowHidden = hidden);
    } on StateError {
      // 起動処理より先に画面が生成された場合は既定値を使用する。
    }
  }

  Future<void> _setRegistrationFlowHidden(bool hidden) async {
    try {
      await LessonRepository.saveHomeRegistrationFlowHidden(hidden);
      if (!mounted) return;
      setState(() => _registrationFlowHidden = hidden);
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('登録案内の表示設定を更新できませんでした: $error')));
    }
  }

  Future<void> _loadDailyMaxPeriods() async {
    try {
      final count = await LessonRepository.loadDailyMaxPeriods();
      if (!mounted) return;
      setState(() => _dailyMaxPeriods = count);
    } on StateError {
      // 起動処理より先に画面が生成された場合は既定値を使用する。
    }
  }

  Future<void> _editDailyMaxPeriods() async {
    final count = await Navigator.push<int>(
      context,
      MaterialPageRoute<int>(
        builder: (_) => DailyMaxPeriodsScreen(initialCount: _dailyMaxPeriods),
      ),
    );
    if (count == null || !mounted) return;
    setState(() => _dailyMaxPeriods = count);
  }

  Future<void> _openSubjectRegistration() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            SubjectRegistrationScreen(termId: LessonRepository.activeTermId),
      ),
    );
    if (!mounted) return;
    setState(_refreshSubjects);
  }

  @override
  Widget build(BuildContext context) {
    final lessonCount = LessonData.lessonsByDay.values.fold<int>(
      0,
      (total, lessons) => total + lessons.length,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('設定'),
        actions: [ActiveTermAction(onTermSelected: widget.onTermSelected)],
      ),
      body: _registrationFlowHidden
          ? Align(
              alignment: Alignment.topLeft,
              child: TextButton.icon(
                onPressed: () => _setRegistrationFlowHidden(false),
                icon: const Icon(Icons.lightbulb_outline),
                label: const Text('登録のおすすめを表示'),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                FutureBuilder<List<String>>(
                  future: _subjectsFuture,
                  builder: (context, snapshot) => Column(
                    children: [
                      if (snapshot.hasError)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text('科目の登録状況を読み込めませんでした: ${snapshot.error}'),
                        ),
                      _RegistrationFlowCard(
                        subjectCount: snapshot.data?.length,
                        lessonCount: lessonCount,
                        dailyMaxPeriods: _dailyMaxPeriods,
                        taskCount: TaskData.tasks.length,
                        onRegisterSubjects: _openSubjectRegistration,
                        onSetDailyMaxPeriods: _editDailyMaxPeriods,
                        onOpenTimetable: () => widget.onSelectTab(1),
                        onOpenAssignments: () => widget.onSelectTab(2),
                        onHide: () => _setRegistrationFlowHidden(true),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _RegistrationFlowCard extends StatelessWidget {
  const _RegistrationFlowCard({
    required this.subjectCount,
    required this.lessonCount,
    required this.dailyMaxPeriods,
    required this.taskCount,
    required this.onRegisterSubjects,
    required this.onSetDailyMaxPeriods,
    required this.onOpenTimetable,
    required this.onOpenAssignments,
    required this.onHide,
  });

  final int? subjectCount;
  final int lessonCount;
  final int dailyMaxPeriods;
  final int taskCount;
  final VoidCallback onRegisterSubjects;
  final VoidCallback onSetDailyMaxPeriods;
  final VoidCallback onOpenTimetable;
  final VoidCallback onOpenAssignments;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '登録はこの順番がおすすめです',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton(onPressed: onHide, child: const Text('表示しない')),
                ],
              ),
            ),
            _RegistrationStep(
              number: '1',
              title: '科目を登録',
              subtitle: subjectCount == null
                  ? '登録状況を確認中...'
                  : subjectCount == 0
                  ? '授業や課題で使う科目を追加します'
                  : '$subjectCount科目登録済み',
              onTap: onRegisterSubjects,
            ),
            _RegistrationStep(
              number: '2',
              title: '1日の最大授業数を設定',
              subtitle: '現在：最大$dailyMaxPeriodsコマ（全曜日共通）',
              onTap: onSetDailyMaxPeriods,
            ),
            _RegistrationStep(
              number: '3',
              title: '時間割を作成',
              subtitle: lessonCount == 0
                  ? '登録した科目を曜日・時限に設定します'
                  : '$lessonCountコマ登録済み',
              onTap: onOpenTimetable,
            ),
            _RegistrationStep(
              number: '4',
              title: '課題を登録',
              subtitle: taskCount == 0
                  ? '科目を選んで課題と締切を追加します'
                  : '$taskCount件登録済み',
              onTap: onOpenAssignments,
            ),
          ],
        ),
      ),
    );
  }
}

class _RegistrationStep extends StatelessWidget {
  const _RegistrationStep({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String number;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: CircleAvatar(radius: 16, child: Text(number)),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
