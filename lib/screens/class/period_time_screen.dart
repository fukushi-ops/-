import 'package:flutter/material.dart';

import '../../data/repository/lesson_repository.dart';

class PeriodTimeScreen extends StatefulWidget {
  const PeriodTimeScreen({super.key});

  @override
  State<PeriodTimeScreen> createState() => _PeriodTimeScreenState();
}

class _PeriodTimeScreenState extends State<PeriodTimeScreen> {
  static const _defaultTimes = [
    '08:50-09:40',
    '09:50-10:40',
    '10:50-11:40',
    '13:00-13:50',
    '14:00-14:50',
    '15:00-15:50',
  ];

  final Map<int, String> _periodTimes = {};
  int _periodCount = LessonRepository.defaultDailyMaxPeriods;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final count = await LessonRepository.loadDailyMaxPeriods();
    final savedTimes = await LessonRepository.loadPeriodTimes();
    if (!mounted) return;
    setState(() {
      _periodCount = count;
      for (var period = 1; period <= count; period++) {
        _periodTimes[period] =
            savedTimes[period] ??
            (period <= _defaultTimes.length
                ? _defaultTimes[period - 1]
                : '08:50-09:40');
      }
      _isLoading = false;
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

  Future<void> _editTime(int period) async {
    final current = _periodTimes[period] ?? '08:50-09:40';
    final parts = current.split('-');
    final start = _parseTime(parts.first);
    final end = parts.length > 1 ? _parseTime(parts[1]) : const TimeOfDay(hour: 9, minute: 40);

    final startTime = await showTimePicker(
      context: context,
      initialTime: start,
    );
    if (startTime == null || !mounted) return;
    final endTime = await showTimePicker(
      context: context,
      initialTime: end,
    );
    if (endTime == null || !mounted) return;

    setState(() {
      _periodTimes[period] =
          '${_formatTime(startTime)}-${_formatTime(endTime)}';
    });
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      await LessonRepository.savePeriodTimes(_periodTimes);
      if (!mounted) return;
      Navigator.pop(context, true);
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('授業時刻を保存できませんでした: $error')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('授業時刻')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (var period = 1; period <= _periodCount; period++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('$period限目'),
                    trailing: TextButton(
                      onPressed: () => _editTime(period),
                      child: Text(_periodTimes[period] ?? '未設定'),
                    ),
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
