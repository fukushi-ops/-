import 'package:flutter/material.dart';

import '../../data/repository/lesson_repository.dart';
import 'lesson_data.dart';

class WeekendClassScreen extends StatefulWidget {
  const WeekendClassScreen({super.key});

  @override
  State<WeekendClassScreen> createState() => _WeekendClassScreenState();
}

class _WeekendClassScreenState extends State<WeekendClassScreen> {
  final Set<String> _selectedDays = {};
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final weekdays = await LessonRepository.loadActiveWeekdays();
    if (!mounted) return;
    setState(() {
      _selectedDays
        ..clear()
        ..addAll(weekdays.where((day) => day == '土' || day == '日'));
      _isLoading = false;
    });
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      final weekdays = await LessonRepository.loadActiveWeekdays();
      final protectedDays = ['土', '日'].where(
        (day) => weekdays.contains(day) &&
            !_selectedDays.contains(day) &&
            (LessonData.lessonsByDay[day]?.isNotEmpty ?? false),
      );
      if (protectedDays.isNotEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${protectedDays.join('・')}曜日には登録済みの授業があるため削除できません。',
            ),
          ),
        );
        return;
      }

      final nextWeekdays = weekdays
          .where((day) => day != '土' && day != '日')
          .toList()
        ..addAll(_selectedDays);
      await LessonRepository.saveActiveWeekdays(nextWeekdays);
      if (!mounted) return;
      Navigator.pop(context, true);
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('土日の設定を保存できませんでした: $error')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('土日の授業')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('授業がある曜日を選択してください。'),
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: _selectedDays.contains('土'),
                  title: const Text('土曜日'),
                  onChanged: (selected) {
                    setState(() {
                      if (selected == true) {
                        _selectedDays.add('土');
                      } else {
                        _selectedDays.remove('土');
                      }
                    });
                  },
                ),
                CheckboxListTile(
                  value: _selectedDays.contains('日'),
                  title: const Text('日曜日'),
                  onChanged: (selected) {
                    setState(() {
                      if (selected == true) {
                        _selectedDays.add('日');
                      } else {
                        _selectedDays.remove('日');
                      }
                    });
                  },
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _isSaving ? null : _save,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(_isSaving ? '保存中...' : '保存'),
                ),
              ],
            ),
    );
  }
}
