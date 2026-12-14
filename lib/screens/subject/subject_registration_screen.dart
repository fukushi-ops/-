import 'package:flutter/material.dart';

import '../../data/repository/lesson_repository.dart';
import '../../data/repository/subject_repository.dart';
import '../../services/home_widget_service.dart';
import '../class/lesson_data.dart';
import '../task/task_data.dart';

class SubjectRegistrationScreen extends StatefulWidget {
  const SubjectRegistrationScreen({super.key, required this.termId});

  final int termId;

  @override
  State<SubjectRegistrationScreen> createState() =>
      _SubjectRegistrationScreenState();
}

class _SubjectRegistrationScreenState extends State<SubjectRegistrationScreen> {
  final _nameController = TextEditingController();
  late Future<List<String>> _subjectsFuture;

  @override
  void initState() {
    super.initState();
    _subjectsFuture = SubjectRepository.load(termId: widget.termId);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _addSubject() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('科目名を入力してください。')));
      return;
    }

    try {
      final added = await SubjectRepository.add(
        termId: widget.termId,
        name: name,
      );
      if (!mounted) return;
      _nameController.clear();
      setState(() {
        _subjectsFuture = SubjectRepository.load(termId: widget.termId);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(added ? '「$name」を登録しました。' : '「$name」はすでに登録されています。'),
        ),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('科目の登録に失敗しました: $error')));
    }
  }

  Future<void> _renameSubject(String oldName) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _EditSubjectDialog(initialName: oldName),
    );
    if (newName == null || !mounted) return;

    final normalizedName = newName.trim();
    if (normalizedName.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('科目名を入力してください。')));
      return;
    }
    if (normalizedName == oldName) return;

    try {
      await SubjectRepository.rename(
        termId: widget.termId,
        oldName: oldName,
        newName: normalizedName,
      );
      _renameActiveTermData(oldName, normalizedName);
      if (!mounted) return;
      setState(() {
        _subjectsFuture = SubjectRepository.load(termId: widget.termId);
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('「$oldName」を「$normalizedName」に変更しました。')));
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('科目名の変更に失敗しました: $error')));
    }
  }

  void _renameActiveTermData(String oldName, String newName) {
    if (LessonRepository.maybeActiveTermId != widget.termId) return;

    var lessonsChanged = false;
    for (final lessons in LessonData.lessonsByDay.values) {
      for (final lesson in lessons) {
        if (lesson.name == oldName) {
          lesson.name = newName;
          lessonsChanged = true;
        }
      }
    }

    var tasksChanged = false;
    for (final task in TaskData.tasks) {
      if (task.subject == oldName) {
        task.subject = newName;
        tasksChanged = true;
      }
    }

    if (tasksChanged) {
      TaskData.notifyChanged();
    } else if (lessonsChanged) {
      HomeWidgetService.refreshInBackground();
    }
  }

  Future<void> _deleteSubject(String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('科目を削除'),
        content: Text('「$name」を削除しますか？授業または課題で使用中の科目は削除できません。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('削除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await SubjectRepository.delete(termId: widget.termId, name: name);
      if (!mounted) return;
      setState(() {
        _subjectsFuture = SubjectRepository.load(termId: widget.termId);
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('「$name」を削除しました。')));
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('科目の削除に失敗しました: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('科目登録')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            '先に科目を登録すると、授業や課題の登録時に選択できます。',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameController,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _addSubject(),
            decoration: const InputDecoration(
              labelText: '科目名',
              hintText: '例：数学',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _addSubject,
            icon: const Icon(Icons.add),
            label: const Text('科目を登録'),
          ),
          const SizedBox(height: 24),
          Text(
            '登録済みの科目',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<String>>(
            future: _subjectsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Text('科目の読み込みに失敗しました: ${snapshot.error}');
              }
              final subjects = snapshot.data!;
              if (subjects.isEmpty) {
                return const Text('まだ科目が登録されていません。');
              }
              return Card(
                child: Column(
                  children: [
                    for (final subject in subjects)
                      ListTile(
                        leading: const Icon(Icons.menu_book_outlined),
                        title: Text(subject),
                        trailing: Wrap(
                          spacing: 0,
                          children: [
                            IconButton(
                              tooltip: '科目名を編集',
                              onPressed: () => _renameSubject(subject),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: '科目を削除',
                              onPressed: () => _deleteSubject(subject),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _EditSubjectDialog extends StatefulWidget {
  const _EditSubjectDialog({required this.initialName});

  final String initialName;

  @override
  State<_EditSubjectDialog> createState() => _EditSubjectDialogState();
}

class _EditSubjectDialogState extends State<_EditSubjectDialog> {
  late final _nameController = TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('科目名を編集'),
      content: TextField(
        controller: _nameController,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (value) => Navigator.pop(context, value),
        decoration: const InputDecoration(
          labelText: '科目名',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('キャンセル'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _nameController.text),
          child: const Text('保存'),
        ),
      ],
    );
  }
}
