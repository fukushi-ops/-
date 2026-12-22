import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/repository/lesson_repository.dart';
import 'class/lesson_data.dart';

class InitialSetupScreen extends StatefulWidget {
  const InitialSetupScreen({super.key, this.onCompleted});

  final VoidCallback? onCompleted;

  @override
  State<InitialSetupScreen> createState() => _InitialSetupScreenState();
}

class _InitialSetupScreenState extends State<InitialSetupScreen> {
  static const _weekdayOrder = ['月', '火', '水', '木', '金', '土', '日'];
  static const _defaultTimes = [
    '08:50-09:40',
    '09:50-10:40',
    '10:50-11:40',
    '13:00-13:50',
    '14:00-14:50',
    '15:00-15:50',
  ];

  final Set<String> _activeWeekdays = {
    '月',
    '火',
    '水',
    '木',
    '金',
    '土',
    '日',
  };
  late int _periodCount;
  final Map<int, String> _periodTimes = {};
  DateTime? _startDate;
  DateTime? _endDate;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _periodCount = LessonRepository.defaultDailyMaxPeriods;
    _load();
  }

  Future<void> _load() async {
    try {
      final weekdays = await LessonRepository.loadActiveWeekdays();
      final periodCount = await LessonRepository.loadDailyMaxPeriods();
      final savedTimes = await LessonRepository.loadPeriodTimes();
      final term = await LessonRepository.loadActiveTerm();
      if (!mounted) return;
      setState(() {
        _activeWeekdays
          ..clear()
          ..addAll(weekdays);
        _periodCount = periodCount;
        for (var period = 1; period <= periodCount; period++) {
          _periodTimes[period] =
              savedTimes[period] ??
              (period <= _defaultTimes.length
                  ? _defaultTimes[period - 1]
                  : '08:50-09:40');
        }
        _startDate = term?.startDate;
        _endDate = term?.endDate;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('初期設定を読み込めませんでした: $error')));
    }
  }

  String _formatDate(DateTime? date) {
    return date == null ? '未設定' : DateFormat('yyyy年M月d日').format(date);
  }

  Future<void> _pickStartDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _startDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (selected != null) setState(() => _startDate = selected);
  }

  Future<void> _pickEndDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _endDate ?? (_startDate ?? DateTime.now()),
      firstDate: _startDate ?? DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (selected != null) setState(() => _endDate = selected);
  }

  Future<void> _pickPeriodTime(int period) async {
    final current = _periodTimes[period] ??
        (period <= _defaultTimes.length
            ? _defaultTimes[period - 1]
            : '08:50-09:40');
    final parts = current.split('-');
    final start = parts.isNotEmpty ? _parseTime(parts[0]) : const TimeOfDay(hour: 8, minute: 50);
    final end = parts.length > 1 ? _parseTime(parts[1]) : const TimeOfDay(hour: 9, minute: 40);

    final startSelected = await showTimePicker(context: context, initialTime: start);
    if (startSelected == null || !mounted) return;
    final endSelected = await showTimePicker(context: context, initialTime: end);
    if (endSelected == null || !mounted) return;

    setState(() {
      _periodTimes[period] =
          '${_formatTime(startSelected)}-${_formatTime(endSelected)}';
    });
  }

  TimeOfDay _parseTime(String value) {
    final parts = value.split(':');
    return TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 8,
      minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 50 : 0,
    );
  }

  String _formatTime(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _save() async {
    if (_activeWeekdays.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('授業がある曜日を1つ以上選択してください。')));
      return;
    }
    final previousWeekdays = await LessonRepository.loadActiveWeekdays();
    if (!mounted) return;
    final removedWeekdays = previousWeekdays
        .where((day) => !_activeWeekdays.contains(day))
        .toList();
    final protectedWeekdays = removedWeekdays
        .where((day) => LessonData.lessonsByDay[day]?.isNotEmpty == true)
        .toList();
    if (protectedWeekdays.isNotEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${protectedWeekdays.join('・')}曜日には登録済みの授業があるため削除できません。',
          ),
        ),
      );
      return;
    }
    if (_startDate == null || _endDate == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('学期の開始日と終了日を入力してください。')));
      return;
    }

    setState(() => _isSaving = true);
    try {
      await LessonRepository.saveActiveWeekdays(_activeWeekdays.toList());
      await LessonRepository.saveDailyMaxPeriods(_periodCount);
      await LessonRepository.savePeriodTimes(_periodTimes);
      await LessonRepository.saveActiveTermDates(
        startDate: _startDate!,
        endDate: _endDate!,
      );
      await LessonRepository.saveInitialSetupCompleted(true);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('初期設定を保存しました')));
      widget.onCompleted?.call();
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('初期設定を保存できませんでした: $error')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          '授業がある曜日',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final day in _weekdayOrder)
              FilterChip(
                label: Text('$day曜日'),
                selected: _activeWeekdays.contains(day),
                onSelected: (selected) {
                  setState(() {
                    if (selected) {
                      _activeWeekdays.add(day);
                    } else {
                      _activeWeekdays.remove(day);
                    }
                  });
                },
              ),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          '授業時間',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        for (var period = 1; period <= _periodCount; period++)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('$period限目'),
            trailing: TextButton(
              onPressed: () => _pickPeriodTime(period),
              child: Text(_periodTimes[period] ?? '未設定'),
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _pickStartDate,
          child: Text('学期開始日：${_formatDate(_startDate)}'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _pickEndDate,
          child: Text('学期終了日：${_formatDate(_endDate)}'),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _isSaving ? null : _save,
          icon: const Icon(Icons.save_outlined),
          label: Text(_isSaving ? '保存中...' : '初期設定を保存'),
        ),
      ],
    );
  }
}
