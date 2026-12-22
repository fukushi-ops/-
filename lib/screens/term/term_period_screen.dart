import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/repository/lesson_repository.dart';

class TermPeriodScreen extends StatefulWidget {
  const TermPeriodScreen({super.key});

  @override
  State<TermPeriodScreen> createState() => _TermPeriodScreenState();
}

class _TermPeriodScreenState extends State<TermPeriodScreen> {
  DateTime? _startDate;
  DateTime? _endDate;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final term = await LessonRepository.loadActiveTerm();
    if (!mounted) return;
    setState(() {
      _startDate = term?.startDate;
      _endDate = term?.endDate;
      _isLoading = false;
    });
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

  Future<void> _save() async {
    if (_startDate == null || _endDate == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('開始日と終了日を入力してください。')));
      return;
    }
    setState(() => _isSaving = true);
    try {
      await LessonRepository.saveActiveTermDates(
        startDate: _startDate!,
        endDate: _endDate!,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('学期期間を保存できませんでした: $error')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('学期期間')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                OutlinedButton(
                  onPressed: _pickStartDate,
                  child: Text('開始日：${_formatDate(_startDate)}'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _pickEndDate,
                  child: Text('終了日：${_formatDate(_endDate)}'),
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
