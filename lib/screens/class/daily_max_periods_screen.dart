import 'package:flutter/material.dart';

import '../../data/repository/lesson_repository.dart';

class DailyMaxPeriodsScreen extends StatefulWidget {
  const DailyMaxPeriodsScreen({super.key, required this.initialCount});

  final int initialCount;

  @override
  State<DailyMaxPeriodsScreen> createState() => _DailyMaxPeriodsScreenState();
}

class _DailyMaxPeriodsScreenState extends State<DailyMaxPeriodsScreen> {
  late int _selectedCount;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _selectedCount = widget.initialCount;
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      await LessonRepository.saveDailyMaxPeriods(_selectedCount);
      if (!mounted) return;
      Navigator.pop(context, _selectedCount);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('最大授業数を保存できませんでした: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('1日の最大授業数')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('各曜日の時間割に表示するコマ数を設定します。'),
            const SizedBox(height: 20),
            DropdownButtonFormField<int>(
              initialValue: _selectedCount,
              decoration: const InputDecoration(labelText: '最大コマ数'),
              items:
                  List.generate(
                        LessonRepository.maxDailyMaxPeriods,
                        (index) => index + 1,
                      )
                      .map(
                        (count) => DropdownMenuItem(
                          value: count,
                          child: Text('$countコマ'),
                        ),
                      )
                      .toList(),
              onChanged: _isSaving
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => _selectedCount = value);
                      }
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
      ),
    );
  }
}
