import 'package:flutter/material.dart';

import '../data/repository/lesson_repository.dart';
import 'class/daily_max_periods_screen.dart';
import 'class/period_time_screen.dart';
import 'class/weekend_class_screen.dart';
import 'subject/subject_registration_screen.dart';
import 'term/term_period_screen.dart';
import 'term/term_management_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.onSelectTab,
    required this.refreshToken,
    required this.onTermSelected,
    this.onSetupCompleted,
  });

  final ValueChanged<int> onSelectTab;
  final int refreshToken;
  final Future<void> Function(int termId) onTermSelected;
  final VoidCallback? onSetupCompleted;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late int _dailyMaxPeriods;

  @override
  void initState() {
    super.initState();
    _dailyMaxPeriods = LessonRepository.dailyMaxPeriods;
  }

  Future<void> _openSubjectRegistration() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SubjectRegistrationScreen(
          termId: LessonRepository.activeTermId,
        ),
      ),
    );
  }

  Future<void> _openDailyMaxPeriods() async {
    final count = await Navigator.push<int>(
      context,
      MaterialPageRoute<int>(
        builder: (_) => DailyMaxPeriodsScreen(initialCount: _dailyMaxPeriods),
      ),
    );
    if (count == null || !mounted) return;
    setState(() => _dailyMaxPeriods = count);
  }

  Future<void> _openWeekendClass() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const WeekendClassScreen(),
      ),
    );
  }

  Future<void> _openPeriodTime() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const PeriodTimeScreen(),
      ),
    );
  }

  Future<void> _openTermPeriod() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const TermPeriodScreen(),
      ),
    );
  }

  Future<void> _openTermManagement() async {
    final selectedTermId = await Navigator.push<int>(
      context,
      MaterialPageRoute<int>(
        builder: (_) => TermManagementScreen(
          currentTermId: LessonRepository.activeTermId,
        ),
      ),
    );
    if (selectedTermId == null || !mounted) return;
    await widget.onTermSelected(selectedTermId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('設定')),
      body: ListView(
        children: [
          Card(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              children: [
                ListTile(
                  title: const Text('科目を登録'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _openSubjectRegistration,
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('1日の最大授業数'),
                  subtitle: Text('現在：最大$_dailyMaxPeriodsコマ（全曜日共通）'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _openDailyMaxPeriods,
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('土日の授業'),
                  subtitle: const Text('土日に授業がある曜日を選択'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _openWeekendClass,
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('授業時刻'),
                  subtitle: const Text('限ごとの開始・終了時刻を編集'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _openPeriodTime,
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('学期期間'),
                  subtitle: const Text('開始日・終了日を設定'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _openTermPeriod,
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('学年・学期'),
                  subtitle: Text(LessonRepository.activeTermName ?? '期間を切り替え'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _openTermManagement,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
