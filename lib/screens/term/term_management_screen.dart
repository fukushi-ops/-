import 'package:flutter/material.dart';

import '../../data/data_main/isar_models.dart';
import '../../data/repository/lesson_repository.dart';

class TermManagementScreen extends StatefulWidget {
  const TermManagementScreen({super.key, required this.currentTermId});

  final int currentTermId;

  @override
  State<TermManagementScreen> createState() => _TermManagementScreenState();
}

class _TermManagementScreenState extends State<TermManagementScreen> {
  late Future<List<AcademicTerm>> _termsFuture;
  bool _isCreating = false;
  final Set<int> _deletingTermIds = {};

  @override
  void initState() {
    super.initState();
    _termsFuture = LessonRepository.loadTerms();
  }

  int get _currentSchoolYear {
    final now = DateTime.now();
    return now.month >= 4 ? now.year : now.year - 1;
  }

  Future<({int schoolYear, String termName})?> _askForTerm() async {
    final yearController = TextEditingController(
      text: _currentSchoolYear.toString(),
    );
    final nameController = TextEditingController();
    try {
      return await showDialog<({int schoolYear, String termName})>(
        context: context,
        builder: (context) {
          String? errorMessage;
          return StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
              title: const Text('期間を作成'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: yearController,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: '年度',
                      hintText: '例：2026',
                      suffixText: '年度',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: '期間名',
                      hintText: '例：1年後期',
                    ),
                    onSubmitted: (_) {
                      final schoolYear = int.tryParse(
                        yearController.text.trim(),
                      );
                      final termName = nameController.text.trim();
                      if (schoolYear != null &&
                          schoolYear >= 2000 &&
                          termName.isNotEmpty) {
                        Navigator.pop(context, (
                          schoolYear: schoolYear,
                          termName: termName,
                        ));
                      }
                    },
                  ),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        errorMessage!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('キャンセル'),
                ),
                FilledButton(
                  onPressed: () {
                    final schoolYear = int.tryParse(yearController.text.trim());
                    final termName = nameController.text.trim();
                    if (schoolYear == null || schoolYear < 2000) {
                      setDialogState(() => errorMessage = '年度を正しく入力してください。');
                      return;
                    }
                    if (termName.isEmpty) {
                      setDialogState(() => errorMessage = '期間名を入力してください。');
                      return;
                    }
                    Navigator.pop(context, (
                      schoolYear: schoolYear,
                      termName: termName,
                    ));
                  },
                  child: const Text('作成'),
                ),
              ],
            ),
          );
        },
      );
    } finally {
      yearController.dispose();
      nameController.dispose();
    }
  }

  Future<void> _createTerm() async {
    if (_isCreating) return;
    setState(() => _isCreating = true);
    try {
      final termInput = await _askForTerm();
      if (!mounted || termInput == null) return;
      final schoolYear = termInput.schoolYear;
      final termName = termInput.termName;
      if (await LessonRepository.termExists(
        schoolYear: schoolYear,
        termName: termName,
      )) {
        if (mounted) _showMessage('同じ年度に同じ期間名がすでにあります。');
        return;
      }

      final createdTerm = await LessonRepository.createTerm(
        schoolYear: schoolYear,
        termName: termName,
      );
      if (!mounted) return;
      Navigator.pop<int>(context, createdTerm.id);
    } on Exception catch (error) {
      if (mounted) _showMessage('期間を作成できませんでした: $error');
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  Future<void> _deleteTerm(AcademicTerm term) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('学期を削除'),
        content: Text(
          '「${term.termName}」を削除しますか？\n'
          'この学期の時間割・科目・課題・出欠記録もすべて削除され、元に戻せません。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('すべて削除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingTermIds.add(term.id));
    try {
      await LessonRepository.deleteTerm(termId: term.id);
      if (!mounted) return;
      setState(() {
        _termsFuture = LessonRepository.loadTerms();
      });
      _showMessage('「${term.termName}」と関連データを削除しました。');
    } on Exception catch (error) {
      if (mounted) _showMessage('学期を削除できませんでした: $error');
    } finally {
      if (mounted) {
        setState(() => _deletingTermIds.remove(term.id));
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('学年・学期の切り替え')),
      body: FutureBuilder<List<AcademicTerm>>(
        future: _termsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('期間を読み込めませんでした: ${snapshot.error}'),
              ),
            );
          }
          final terms = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                '時間割・科目・課題を期間ごとに管理できます。期間名は自由に設定できます。',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              for (final term in terms)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Icon(
                      term.id == widget.currentTermId
                          ? Icons.check_circle
                          : Icons.calendar_month_outlined,
                      color: term.id == widget.currentTermId
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                    title: Text(term.termName),
                    subtitle: Text('${term.schoolYear}年度'),
                    trailing: term.id == widget.currentTermId
                        ? const Text('使用中')
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: '学期を削除',
                                onPressed: _deletingTermIds.contains(term.id)
                                    ? null
                                    : () => _deleteTerm(term),
                                icon: _deletingTermIds.contains(term.id)
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.delete_outline),
                              ),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                    onTap: () => Navigator.pop<int>(context, term.id),
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isCreating ? null : _createTerm,
        icon: const Icon(Icons.add),
        label: const Text('期間を追加'),
      ),
    );
  }
}
