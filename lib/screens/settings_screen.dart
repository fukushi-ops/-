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
        builder: (_) =>
            SubjectRegistrationScreen(termId: LessonRepository.activeTermId),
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
      MaterialPageRoute<void>(builder: (_) => const WeekendClassScreen()),
    );
  }

  Future<void> _openPeriodTime() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const PeriodTimeScreen()),
    );
  }

  Future<void> _openTermPeriod() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const TermPeriodScreen()),
    );
  }

  Future<void> _openTermManagement() async {
    final selectedTermId = await Navigator.push<int>(
      context,
      MaterialPageRoute<int>(
        builder: (_) =>
            TermManagementScreen(currentTermId: LessonRepository.activeTermId),
      ),
    );
    if (selectedTermId == null || !mounted) return;
    await widget.onTermSelected(selectedTermId);
  }

  Widget _settingTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: colorScheme.primary, size: 22),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
        subtitle,
        style: TextStyle(color: colorScheme.onSurfaceVariant, height: 1.25),
      ),
      trailing: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.chevron_right_rounded,
          size: 20,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      onTap: onTap,
    );
  }

  Widget _settingCard(List<Widget> children) {
    final items = <Widget>[];
    for (var index = 0; index < children.length; index++) {
      items.add(children[index]);
      if (index != children.length - 1) {
        items.add(const Divider(height: 1, indent: 76, endIndent: 16));
      }
    }
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: items),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      appBar: AppBar(title: const Text('設定'), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _settingCard([
            _settingTile(
              icon: Icons.menu_book_outlined,
              title: '科目を登録',
              subtitle: '科目や教員の表示に使う科目を管理',
              onTap: _openSubjectRegistration,
            ),
            _settingTile(
              icon: Icons.grid_view_rounded,
              title: '1日の最大授業数',
              subtitle: '現在：最大$_dailyMaxPeriodsコマ（全曜日共通）',
              onTap: _openDailyMaxPeriods,
            ),
            _settingTile(
              icon: Icons.weekend_outlined,
              title: '土日の授業',
              subtitle: '土日に授業がある曜日を選択',
              onTap: _openWeekendClass,
            ),
            _settingTile(
              icon: Icons.schedule_outlined,
              title: '授業時刻',
              subtitle: '限ごとの開始・終了時刻を編集',
              onTap: _openPeriodTime,
            ),
            _settingTile(
              icon: Icons.date_range_outlined,
              title: '学期期間',
              subtitle: '開始日・終了日を設定',
              onTap: _openTermPeriod,
            ),
            _settingTile(
              icon: Icons.school_outlined,
              title: '学年・学期',
              subtitle: LessonRepository.activeTermName ?? '期間を切り替え',
              onTap: _openTermManagement,
            ),
          ]),
          const SizedBox(height: 12),
          Text(
            '設定は自動で保存されます',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
